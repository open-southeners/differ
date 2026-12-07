import Foundation

/// Finds which words changed between a removed line and the added line that replaced it.
public enum InlineDiffer {
    /// Splits a line into word, whitespace and punctuation tokens.
    static func tokenize(_ text: String) -> [Substring] {
        var tokens: [Substring] = []
        var start = text.startIndex
        var current: TokenClass?
        for index in text.indices {
            let cls = TokenClass(text[index])
            if let current, cls == current, cls != .punctuation {
                continue
            }
            if index != start { tokens.append(text[start ..< index]) }
            start = index
            current = cls
        }
        if start != text.endIndex { tokens.append(text[start...]) }
        return tokens
    }

    enum TokenClass: Equatable {
        case word, space, punctuation
        init(_ c: Character) {
            if c.isLetter || c.isNumber || c == "_" { self = .word }
            else if c.isWhitespace { self = .space }
            else { self = .punctuation }
        }
    }

    /// Changed character ranges in `old` and `new`, or nil when the lines are too different to be worth highlighting.
    public static func changes(old: String, new: String) -> (old: [Range<Int>], new: [Range<Int>])? {
        let a = tokenize(old)
        let b = tokenize(new)
        let difference = b.difference(from: a)

        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in difference {
            switch change {
            case let .remove(offset, _, _): removed.insert(offset)
            case let .insert(offset, _, _): inserted.insert(offset)
            }
        }

        // Skip highlighting when almost nothing is shared: the whole line is the change.
        let sharedChars = a.enumerated().filter { !removed.contains($0.offset) }.reduce(0) { $0 + $1.element.count }
        let longest = max(old.count, new.count)
        if longest > 0, sharedChars * 10 < longest * 3 { return nil }

        return (ranges(of: removed, in: a), ranges(of: inserted, in: b))
    }

    /// Merges the character spans of the given token indices into ranges.
    static func ranges(of marked: Set<Int>, in tokens: [Substring]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var offset = 0
        for (index, token) in tokens.enumerated() {
            let length = token.count
            if marked.contains(index) {
                if let last = result.last, last.upperBound == offset {
                    result[result.count - 1] = last.lowerBound ..< offset + length
                } else {
                    result.append(offset ..< offset + length)
                }
            }
            offset += length
        }
        return result
    }

    /// Pairs each run of removed lines with the added lines that follow it and fills in `inlineChanges`.
    public static func annotate(_ lines: inout [DiffLine]) {
        var index = 0
        while index < lines.count {
            guard lines[index].kind == .removed else { index += 1; continue }
            let removedStart = index
            while index < lines.count, lines[index].kind == .removed { index += 1 }
            let addedStart = index
            while index < lines.count, lines[index].kind == .added { index += 1 }
            let removedCount = addedStart - removedStart
            let addedCount = index - addedStart
            for k in 0 ..< min(removedCount, addedCount) {
                let r = removedStart + k
                let a = addedStart + k
                if let found = changes(old: lines[r].text, new: lines[a].text) {
                    lines[r].inlineChanges = found.old
                    lines[a].inlineChanges = found.new
                }
            }
        }
    }
}
