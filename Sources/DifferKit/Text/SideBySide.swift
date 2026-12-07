import Foundation

/// One row of a side-by-side view: a line on the left, a line on the right, or both.
public struct SideBySideRow: Sendable, Hashable {
    public var left: DiffLine?
    public var right: DiffLine?

    public init(left: DiffLine?, right: DiffLine?) {
        self.left = left
        self.right = right
    }
}

extension DiffHunk {
    /// Lays the hunk out in two columns: context on both sides, removed lines opposite the lines that replaced them.
    public var sideBySideRows: [SideBySideRow] {
        var rows: [SideBySideRow] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            if line.kind == .context {
                rows.append(SideBySideRow(left: line, right: line))
                index += 1
                continue
            }
            var removed: [DiffLine] = []
            var added: [DiffLine] = []
            while index < lines.count, lines[index].kind == .removed { removed.append(lines[index]); index += 1 }
            while index < lines.count, lines[index].kind == .added { added.append(lines[index]); index += 1 }
            for k in 0 ..< max(removed.count, added.count) {
                rows.append(SideBySideRow(
                    left: k < removed.count ? removed[k] : nil,
                    right: k < added.count ? added[k] : nil
                ))
            }
        }
        return rows
    }
}
