import Foundation
import SwiftTreeSitter
import Synchronization

/// Parses text with tree-sitter and runs the language's highlight query over it.
public enum SyntaxHighlighter {
    /// Texts longer than this (in UTF-16 units) aren't highlighted: parsing them would hold up the diff.
    static let maximumLength = 4_000_000

    /// Highlights some of a text's lines.
    ///
    /// - Parameters:
    ///   - lines: the text's lines, without their newlines.
    ///   - wanted: the 0-based indices of the lines to return spans for; nil for all of them.
    ///   - plainWhereInvalid: leaves lines the parser couldn't make sense of plain, for fragments
    ///     (a patch's hunks) that may start in the middle of a comment or string.
    /// - Returns: each wanted line's spans, keyed by its 0-based index. Lines with nothing highlighted are left out.
    public static func highlight(
        lines: [String], language: SyntaxLanguage, wanted: ClosedRange<Int>? = nil, plainWhereInvalid: Bool = false
    ) -> [Int: [SyntaxSpan]] {
        guard !lines.isEmpty, let query = query(for: language) else { return [:] }
        let wanted = (wanted ?? 0 ... lines.count - 1).clamped(to: 0 ... lines.count - 1)

        // Where each line starts in the joined text, in UTF-16 units (tree-sitter's ranges are in UTF-16 here).
        var lineStarts: [Int] = []
        lineStarts.reserveCapacity(lines.count + 1)
        var offset = 0
        for line in lines {
            lineStarts.append(offset)
            offset += line.utf16.count + 1
        }
        lineStarts.append(offset)
        guard offset <= maximumLength else { return [:] }

        let text = lines.joined(separator: "\n")
        let parser = Parser()
        guard (try? parser.setLanguage(language.language)) != nil, let tree = parser.parse(text) else { return [:] }

        let region = NSRange(location: lineStarts[wanted.lowerBound], length: lineStarts[wanted.upperBound + 1] - 1 - lineStarts[wanted.lowerBound])
        guard region.length > 0 else { return [:] }
        let cursor = query.execute(in: tree)
        cursor.setRange(region)
        // Patterns' predicates (`#match?`, `#eq?`…) are checked against the text.
        let context = Predicate.Context(string: text)

        var captures: [Capture] = []
        while let match = cursor.next() {
            guard match.allowed(in: context) else { continue }
            for capture in match.captures {
                guard let name = capture.name, let paint = Paint(captureName: name) else { continue }
                let range = NSIntersectionRange(capture.range, region)
                guard range.length > 0 else { continue }
                captures.append(Capture(range: range, outerLength: capture.range.length, pattern: match.patternIndex, paint: paint))
            }
        }
        // Outer nodes first, so what's inside them paints over them; for the same node, later patterns win.
        captures.sort {
            if $0.range.location != $1.range.location { return $0.range.location < $1.range.location }
            if $0.outerLength != $1.outerLength { return $0.outerLength > $1.outerLength }
            return $0.pattern < $1.pattern
        }

        var painted = [Paint](repeating: .plain, count: region.length)
        for capture in captures {
            let start = capture.range.location - region.location
            for index in start ..< start + capture.range.length {
                painted[index] = capture.paint
            }
        }

        if plainWhereInvalid, let errors = errorQuery(for: language) {
            let cursor = errors.execute(in: tree)
            cursor.setRange(region)
            while let match = cursor.next() {
                for capture in match.captures {
                    let range = NSIntersectionRange(capture.range, region)
                    // The whole of each line the error touches goes plain.
                    let first = lineIndex(containing: range.location, lineStarts)
                    let last = lineIndex(containing: range.location + max(range.length - 1, 0), lineStarts)
                    let start = lineStarts[first] - region.location
                    let end = min(lineStarts[last + 1] - 1 - region.location, painted.count)
                    for index in max(start, 0) ..< max(end, max(start, 0)) { painted[index] = .plain }
                }
            }
        }

        var result: [Int: [SyntaxSpan]] = [:]
        for lineIndex in wanted {
            let spans = spans(of: lines[lineIndex], startingAt: lineStarts[lineIndex] - region.location, in: painted)
            if !spans.isEmpty { result[lineIndex] = spans }
        }
        return result
    }

    /// One line's painted kinds as `Character` ranges.
    private static func spans(of line: String, startingAt start: Int, in painted: [Paint]) -> [SyntaxSpan] {
        var spans: [SyntaxSpan] = []
        var utf16 = start
        var current: (kind: SyntaxKind, start: Int)?
        var characterIndex = 0
        for character in line {
            let kind = utf16 < painted.count ? painted[utf16].kind : nil
            if current?.kind != kind {
                if let open = current { spans.append(SyntaxSpan(range: open.start ..< characterIndex, kind: open.kind)) }
                current = kind.map { ($0, characterIndex) }
            }
            utf16 += character.utf16.count
            characterIndex += 1
        }
        if let open = current { spans.append(SyntaxSpan(range: open.start ..< characterIndex, kind: open.kind)) }
        return spans
    }

    /// The 0-based line holding a UTF-16 offset.
    private static func lineIndex(containing offset: Int, _ lineStarts: [Int]) -> Int {
        var low = 0, high = lineStarts.count - 2
        while low < high {
            let middle = (low + high + 1) / 2
            if lineStarts[middle] <= offset { low = middle } else { high = middle - 1 }
        }
        return low
    }

    // MARK: Queries

    private static let queries = Mutex<[SyntaxLanguage: Query]>([:])
    private static let errorQueries = Mutex<[SyntaxLanguage: Query]>([:])

    /// Finds the parser's error nodes.
    static func errorQuery(for language: SyntaxLanguage) -> Query? {
        if let query = errorQueries.withLock({ $0[language] }) { return query }
        guard let query = try? Query(language: language.language, data: Data("(ERROR) @error".utf8)) else { return nil }
        errorQueries.withLock { $0[language] = query }
        return query
    }

    /// The language's compiled highlight query, built once.
    static func query(for language: SyntaxLanguage) -> Query? {
        if let query = queries.withLock({ $0[language] }) { return query }
        let source = language.queryFiles.compactMap { name in
            Bundle.module.url(forResource: name, withExtension: "scm", subdirectory: "Queries")
                .flatMap { try? Data(contentsOf: $0) }
        }
        guard source.count == language.queryFiles.count,
              let query = try? Query(language: language.language, data: Data(source.joined(separator: Data("\n".utf8))))
        else { return nil }
        queries.withLock { $0[language] = query }
        return query
    }
}

/// One capture to paint.
private struct Capture {
    var range: NSRange
    /// The whole node's length, before clipping to the region; orders nested captures.
    var outerLength: Int
    var pattern: Int
    var paint: Paint
}

/// What one UTF-16 unit is painted as: a kind, or the plain text colour.
private enum Paint: Equatable {
    case plain
    case kind(SyntaxKind)

    /// Nil for captures that don't colour anything (`@spell`, `@local.scope`, `@embedded`…);
    /// `.plain` for those that reset to the text colour (variables, punctuation, operators).
    init?(captureName: String) {
        if let kind = SyntaxKind(captureName: captureName) {
            self = .kind(kind)
            return
        }
        let head = captureName.split(separator: ".").first.map(String.init) ?? ""
        guard ["variable", "punctuation", "operator", "parameter", "none", "text"].contains(head) else { return nil }
        self = .plain
    }

    var kind: SyntaxKind? {
        if case let .kind(kind) = self { kind } else { nil }
    }
}
