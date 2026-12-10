import DifferKit
import DifferSyntax

/// A file diff flattened into rows for both layouts, built once off the main actor.
struct DiffRows: Sendable {
    let unified: [DiffRow]
    let split: [DiffRow]
    /// Digits needed for the largest line number, to size the gutters.
    let numberDigits: Int

    init(_ file: FileDiff, syntax: DiffSyntax = .none) {
        var unified: [DiffRow] = []
        var split: [DiffRow] = []
        var largest = 1
        for hunk in file.hunks {
            unified.append(DiffRow(id: unified.count, content: .hunk(hunk.header)))
            split.append(DiffRow(id: split.count, content: .hunk(hunk.header)))
            for line in hunk.lines {
                unified.append(DiffRow(id: unified.count, content: .line(line, syntax.spans(for: line))))
            }
            for pair in hunk.sideBySideRows {
                let left = pair.left.map(syntax.spans(for:)) ?? []
                let right = pair.right.map(syntax.spans(for:)) ?? []
                split.append(DiffRow(id: split.count, content: .pair(pair, left: left, right: right)))
            }
            largest = max(largest, hunk.oldStart + hunk.oldCount, hunk.newStart + hunk.newCount)
        }
        self.unified = unified
        self.split = split
        numberDigits = String(largest).count
    }
}
