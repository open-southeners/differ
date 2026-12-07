import DifferKit

/// A file diff flattened into rows for both layouts, built once off the main actor.
struct DiffRows: Sendable {
    let unified: [DiffRow]
    let split: [DiffRow]
    /// Digits needed for the largest line number, to size the gutters.
    let numberDigits: Int

    init(_ file: FileDiff) {
        var unified: [DiffRow] = []
        var split: [DiffRow] = []
        var largest = 1
        for hunk in file.hunks {
            unified.append(DiffRow(id: unified.count, content: .hunk(hunk.header)))
            split.append(DiffRow(id: split.count, content: .hunk(hunk.header)))
            for line in hunk.lines {
                unified.append(DiffRow(id: unified.count, content: .line(line)))
            }
            for pair in hunk.sideBySideRows {
                split.append(DiffRow(id: split.count, content: .pair(pair)))
            }
            largest = max(largest, hunk.oldStart + hunk.oldCount, hunk.newStart + hunk.newCount)
        }
        self.unified = unified
        self.split = split
        numberDigits = String(largest).count
    }
}
