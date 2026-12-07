import Foundation

/// Options that change which lines count as equal.
public struct TextDiffOptions: Sendable, Hashable {
    /// Lines that differ only in whitespace are treated as equal.
    public var ignoreWhitespace: Bool
    /// Lines that differ only in letter case are treated as equal.
    public var ignoreCase: Bool
    /// A trailing `\r` (Windows line endings) is ignored when comparing.
    public var ignoreLineEndings: Bool
    /// Unchanged lines shown around each change.
    public var contextLines: Int
    /// Compute word-level highlights between paired removed/added lines.
    public var inlineHighlights: Bool

    public init(
        ignoreWhitespace: Bool = false,
        ignoreCase: Bool = false,
        ignoreLineEndings: Bool = true,
        contextLines: Int = 3,
        inlineHighlights: Bool = true
    ) {
        self.ignoreWhitespace = ignoreWhitespace
        self.ignoreCase = ignoreCase
        self.ignoreLineEndings = ignoreLineEndings
        self.contextLines = contextLines
        self.inlineHighlights = inlineHighlights
    }

    public static let `default` = TextDiffOptions()
}

/// Text split into lines, remembering whether it ended with a newline.
public struct LineBuffer: Sendable, Hashable {
    public var lines: [String]
    public var endsWithNewline: Bool

    public init(_ text: String) {
        if text.isEmpty {
            lines = []
            endsWithNewline = true
            return
        }
        var parts = Self.splitOnNewlines(text)
        if parts.last == "" {
            parts.removeLast()
            endsWithNewline = true
        } else {
            endsWithNewline = false
        }
        lines = parts
    }

    /// Splits on LF bytes. Splitting by `Character` would miss CRLF, which Swift treats as one character.
    static func splitOnNewlines(_ text: String) -> [String] {
        var parts: [String] = []
        let utf8 = text.utf8
        var start = utf8.startIndex
        var index = start
        while index != utf8.endIndex {
            if utf8[index] == 0x0A {
                parts.append(String(decoding: utf8[start ..< index], as: UTF8.self))
                start = utf8.index(after: index)
            }
            index = utf8.index(after: index)
        }
        parts.append(String(decoding: utf8[start...], as: UTF8.self))
        return parts
    }
}

/// Computes line diffs between two texts (Myers' algorithm, via the standard library's `CollectionDifference`).
public enum TextDiffer {
    /// One step of an edit script.
    public enum Edit: Sendable, Hashable {
        case equal(old: Int, new: Int)
        case delete(old: Int)
        case insert(new: Int)
    }

    /// Diffs two texts and groups the result into hunks.
    public static func diff(old: String, new: String, options: TextDiffOptions = .default) -> [DiffHunk] {
        diff(old: LineBuffer(old), new: LineBuffer(new), options: options)
    }

    public static func diff(old: LineBuffer, new: LineBuffer, options: TextDiffOptions = .default) -> [DiffHunk] {
        let script = editScript(
            old: old.lines, new: new.lines, options: options,
            oldMissingNewline: !old.endsWithNewline, newMissingNewline: !new.endsWithNewline
        )
        var hunks = makeHunks(script: script, old: old, new: new, context: max(0, options.contextLines))
        if options.inlineHighlights {
            for index in hunks.indices {
                InlineDiffer.annotate(&hunks[index].lines)
            }
        }
        return hunks
    }

    /// Builds a full `FileDiff` for two texts.
    public static func fileDiff(
        old: String,
        new: String,
        oldPath: String?,
        newPath: String?,
        options: TextDiffOptions = .default
    ) -> FileDiff {
        let hunks = diff(old: old, new: new, options: options)
        let status: FileStatus
        if oldPath == nil { status = .added }
        else if newPath == nil { status = .deleted }
        else if hunks.isEmpty { status = oldPath == newPath ? .unchanged : .renamed }
        else { status = oldPath == newPath ? .modified : .renamed }
        return FileDiff(oldPath: oldPath, newPath: newPath, status: status, hunks: hunks)
    }

    /// The minimal edit script turning `old` into `new`.
    /// - Parameters:
    ///   - oldMissingNewline: The old text's last line has no newline, so it never equals a last line that has one.
    ///   - newMissingNewline: The same for the new text.
    public static func editScript(
        old: [String],
        new: [String],
        options: TextDiffOptions = .default,
        oldMissingNewline: Bool = false,
        newMissingNewline: Bool = false
    ) -> [Edit] {
        // Intern each (normalized) line to an integer so the diff compares integers, not strings.
        var table: [String: Int] = [:]
        func key(_ line: String) -> Int {
            let normalized = normalize(line, options)
            if let id = table[normalized] { return id }
            let id = table.count
            table[normalized] = id
            return id
        }
        var a = old.map(key)
        var b = new.map(key)
        // A missing final newline is a real difference (git shows it as a change), unless both sides lack it.
        if oldMissingNewline != newMissingNewline {
            if oldMissingNewline, !a.isEmpty { a[a.count - 1] = -1 - a[a.count - 1] }
            if newMissingNewline, !b.isEmpty { b[b.count - 1] = -1 - b[b.count - 1] }
        }

        // Trim the common prefix and suffix: cheap and keeps the Myers search small.
        var prefix = 0
        while prefix < a.count, prefix < b.count, a[prefix] == b[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < a.count - prefix, suffix < b.count - prefix,
              a[a.count - 1 - suffix] == b[b.count - 1 - suffix] { suffix += 1 }

        let midA = a[prefix ..< a.count - suffix]
        let midB = b[prefix ..< b.count - suffix]

        var removed = Set<Int>()
        var inserted = Set<Int>()
        if midA.isEmpty {
            inserted = Set(midB.indices)
        } else if midB.isEmpty {
            removed = Set(midA.indices)
        } else {
            let difference = Array(midB).difference(from: Array(midA))
            for change in difference {
                switch change {
                case let .remove(offset, _, _): removed.insert(offset + prefix)
                case let .insert(offset, _, _): inserted.insert(offset + prefix)
                }
            }
        }

        var script: [Edit] = []
        script.reserveCapacity(max(a.count, b.count))
        var i = 0
        var j = 0
        while i < a.count || j < b.count {
            if i < a.count, removed.contains(i) {
                script.append(.delete(old: i)); i += 1
            } else if j < b.count, inserted.contains(j) {
                script.append(.insert(new: j)); j += 1
            } else if i < a.count, j < b.count {
                script.append(.equal(old: i, new: j)); i += 1; j += 1
            } else if i < a.count {
                script.append(.delete(old: i)); i += 1
            } else {
                script.append(.insert(new: j)); j += 1
            }
        }
        return script
    }

    static func normalize(_ line: String, _ options: TextDiffOptions) -> String {
        var line = line
        if options.ignoreLineEndings, line.hasSuffix("\r") { line.removeLast() }
        if options.ignoreWhitespace { line = line.filter { !$0.isWhitespace } }
        if options.ignoreCase { line = line.lowercased() }
        return line
    }

    /// Groups an edit script into hunks with `context` unchanged lines around each change.
    static func makeHunks(script: [Edit], old: LineBuffer, new: LineBuffer, context: Int) -> [DiffHunk] {
        let changeIndices = script.indices.filter {
            if case .equal = script[$0] { return false } else { return true }
        }
        guard !changeIndices.isEmpty else { return [] }

        // Merge changes whose context windows touch.
        var ranges: [ClosedRange<Int>] = []
        for index in changeIndices {
            let low = max(0, index - context)
            let high = min(script.count - 1, index + context)
            if let last = ranges.last, low <= last.upperBound + 1 {
                ranges[ranges.count - 1] = last.lowerBound ... max(last.upperBound, high)
            } else {
                ranges.append(low ... high)
            }
        }

        let oldLast = old.lines.count - 1
        let newLast = new.lines.count - 1

        return ranges.map { range in
            var lines: [DiffLine] = []
            var oldStart: Int?
            var newStart: Int?
            var oldCount = 0
            var newCount = 0
            // Where this hunk sits when one side contributes no lines.
            var oldAnchor = 0
            var newAnchor = 0
            for k in script[..<range.lowerBound] {
                switch k {
                case .equal: oldAnchor += 1; newAnchor += 1
                case .delete: oldAnchor += 1
                case .insert: newAnchor += 1
                }
            }

            for edit in script[range] {
                switch edit {
                case let .equal(o, n):
                    oldStart = oldStart ?? o
                    newStart = newStart ?? n
                    oldCount += 1; newCount += 1
                    lines.append(DiffLine(
                        kind: .context, text: old.lines[o], oldNumber: o + 1, newNumber: n + 1,
                        missingNewline: (o == oldLast && !old.endsWithNewline) || (n == newLast && !new.endsWithNewline)
                    ))
                case let .delete(o):
                    oldStart = oldStart ?? o
                    oldCount += 1
                    lines.append(DiffLine(
                        kind: .removed, text: old.lines[o], oldNumber: o + 1,
                        missingNewline: o == oldLast && !old.endsWithNewline
                    ))
                case let .insert(n):
                    newStart = newStart ?? n
                    newCount += 1
                    lines.append(DiffLine(
                        kind: .added, text: new.lines[n], newNumber: n + 1,
                        missingNewline: n == newLast && !new.endsWithNewline
                    ))
                }
            }

            // Unified diff convention: an empty side's start is the line before the hunk.
            let oldHeaderStart = oldCount == 0 ? oldAnchor : (oldStart ?? 0) + 1
            let newHeaderStart = newCount == 0 ? newAnchor : (newStart ?? 0) + 1
            return DiffHunk(
                oldStart: oldHeaderStart, oldCount: oldCount,
                newStart: newHeaderStart, newCount: newCount,
                lines: lines
            )
        }
    }
}
