import DifferKit

/// Syntax highlighting for the lines of one file diff.
public struct DiffSyntax: Sendable {
    /// Spans by 1-based line number on each side.
    private var old: [Int: [SyntaxSpan]] = [:]
    private var new: [Int: [SyntaxSpan]] = [:]

    public static let none = DiffSyntax()

    private init() {}

    /// Highlights a diff's lines.
    ///
    /// - Parameters:
    ///   - oldText, newText: each side's whole text, when known. Code is parsed in its full context then;
    ///     without it (a patch) each side is rebuilt from the hunks' lines.
    ///   - language: the language to use; by default the one the file's name says.
    public init(file: FileDiff, oldText: String? = nil, newText: String? = nil, language: SyntaxLanguage? = nil) {
        guard !file.isBinary, !file.hunks.isEmpty,
              let language = language ?? file.primaryPath.flatMap(SyntaxLanguage.init(path:))
        else { return }
        old = Self.highlight(file: file, side: .old, text: oldText, language: language)
        new = Self.highlight(file: file, side: .new, text: newText, language: language)
    }

    /// The spans for a line as the diff shows it. Context lines show the old side's text.
    public func spans(for line: DiffLine) -> [SyntaxSpan] {
        switch line.kind {
        case .added: line.newNumber.flatMap { new[$0] } ?? []
        case .removed, .context: line.oldNumber.flatMap { old[$0] } ?? []
        }
    }

    public var isEmpty: Bool { old.isEmpty && new.isEmpty }

    private enum Side { case old, new }

    private static func highlight(file: FileDiff, side: Side, text: String?, language: SyntaxLanguage) -> [Int: [SyntaxSpan]] {
        // The side's lines that the diff shows, by line number.
        var shown: [(number: Int, text: String)] = []
        for hunk in file.hunks {
            for line in hunk.lines {
                switch (side, line.kind) {
                case (.old, .removed), (.old, .context):
                    if let number = line.oldNumber { shown.append((number, line.text)) }
                case (.new, .added):
                    if let number = line.newNumber { shown.append((number, line.text)) }
                case (.new, .context):
                    // Context lines are drawn with the old side's spans, but they're part of the new side's code too.
                    if let number = line.newNumber { shown.append((number, line.text)) }
                default:
                    break
                }
            }
        }
        guard let first = shown.map(\.number).min(), let last = shown.map(\.number).max() else { return [:] }

        if let text {
            let lines = LineBuffer(text).lines
            guard last <= lines.count else { return [:] }
            let spans = SyntaxHighlighter.highlight(lines: lines, language: language, wanted: (first - 1) ... (last - 1))
            return Dictionary(uniqueKeysWithValues: spans.map { ($0.key + 1, $0.value) })
        }

        // A patch: the hunks' lines are all there is of the file. Each hunk is parsed on its own, and
        // since one can start inside a comment or string, lines the parser can't read stay plain.
        var result: [Int: [SyntaxSpan]] = [:]
        var hunkStart = 0
        while hunkStart < shown.count {
            var hunkEnd = hunkStart + 1
            while hunkEnd < shown.count, shown[hunkEnd].number == shown[hunkEnd - 1].number + 1 { hunkEnd += 1 }
            let hunk = shown[hunkStart ..< hunkEnd]
            let spans = SyntaxHighlighter.highlight(lines: hunk.map(\.text), language: language, plainWhereInvalid: true)
            for (index, lineSpans) in spans {
                result[hunk[hunkStart + index].number] = lineSpans
            }
            hunkStart = hunkEnd
        }
        return result
    }
}
