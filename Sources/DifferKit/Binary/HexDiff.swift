import Foundation

/// One byte position in a hex comparison: the old byte, the new byte, or both.
public struct HexCell: Sendable, Hashable {
    /// Nil when this position only exists in the new file (an inserted byte).
    public var old: UInt8?
    /// Nil when this position only exists in the old file (a removed byte).
    public var new: UInt8?

    public init(old: UInt8?, new: UInt8?) {
        self.old = old
        self.new = new
    }

    public var isChanged: Bool { old != new }
}

/// Sixteen cells of a hex dump, with the file offset each side starts at.
public struct HexRow: Sendable, Hashable {
    /// Offset of the first old byte in this row; nil when the row has no old bytes.
    public var oldOffset: Int?
    public var newOffset: Int?
    public var cells: [HexCell]

    public var hasChanges: Bool { cells.contains(where: \.isChanged) }
}

/// A row to show, or a run of identical rows folded away.
public enum HexDiffLine: Sendable, Hashable {
    case row(HexRow)
    case skipped(rows: Int)
}

/// How bytes were matched up between the two files.
public enum HexAlignment: Sendable, Hashable {
    /// Byte N is compared with byte N.
    case byOffset
    /// Inserted and removed bytes were found, so later bytes still line up.
    case aligned
}

/// The result of comparing two files byte by byte.
public struct HexDiff: Sendable {
    public var lines: [HexDiffLine]
    public var oldSize: Int
    public var newSize: Int
    /// Positions whose bytes differ, counting inserted and removed bytes.
    public var changedBytes: Int
    public var alignment: HexAlignment
    /// True when the output stopped at `maxRows`; the files may differ further on.
    public var truncated: Bool

    public var isIdentical: Bool { changedBytes == 0 }
}

/// Compares binary files as hex dumps.
public enum HexDiffer {
    public static let bytesPerRow = 16
    /// Above this, a changed region is compared offset by offset instead of searched for insertions.
    public static let alignLimit = 4096
    /// How far ahead a by-offset comparison looks for the files to line up again.
    static let resyncDistance = 64
    /// Bytes that must match for a realignment to count.
    static let resyncWindow = 16
    /// Files above this size aren't compared.
    public static let maxFileSize = 64 * 1024 * 1024

    /// - Parameters:
    ///   - context: Unchanged rows kept around each changed row; the rest are folded into `.skipped`.
    ///   - maxRows: Rows to produce at most, so a huge difference can't exhaust memory.
    public static func compare(_ old: Data, _ new: Data, context: Int = 2, maxRows: Int = 100_000) -> HexDiff {
        let a = [UInt8](old)
        let b = [UInt8](new)

        // Common prefix and suffix are equal by definition; only the middle needs work.
        var prefix = 0
        while prefix < a.count, prefix < b.count, a[prefix] == b[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < a.count - prefix, suffix < b.count - prefix,
              a[a.count - 1 - suffix] == b[b.count - 1 - suffix] { suffix += 1 }
        let midA = prefix ..< a.count - suffix
        let midB = prefix ..< b.count - suffix

        var builder = Builder(old: a, new: b, context: context, maxRows: maxRows)
        builder.appendEqual(prefix)

        // Same size usually means bytes were overwritten in place; otherwise look for insertions,
        // which is cheap when one side's middle is empty (a pure insertion or removal) or small.
        let sameSize = a.count == b.count
        let alignable = midA.isEmpty || midB.isEmpty || (midA.count <= alignLimit && midB.count <= alignLimit)
        var alignment: HexAlignment
        if !sameSize, alignable {
            builder.appendAligned(Array(a[midA]), Array(b[midB]))
            alignment = .aligned
        } else {
            let realigned = builder.appendByOffset(oldCount: midA.count, newCount: midB.count, resync: !sameSize)
            alignment = realigned ? .aligned : .byOffset
        }
        builder.appendEqual(suffix)
        builder.finish()

        return HexDiff(
            lines: builder.lines, oldSize: a.count, newSize: b.count,
            changedBytes: builder.changedBytes, alignment: alignment, truncated: builder.truncated
        )
    }

    /// Lays cells out in rows and keeps only changed rows plus their context.
    struct Builder {
        let old: [UInt8]
        let new: [UInt8]
        let context: Int
        let maxRows: Int

        var lines: [HexDiffLine] = []
        var changedBytes = 0
        var truncated = false

        private var emittedRows = 0
        private var current: [HexCell] = []
        private var currentOld: Int?
        private var currentNew: Int?
        /// Next byte offset on each side.
        private var oldPosition = 0
        private var newPosition = 0
        /// Unchanged rows held back in case a change follows.
        private var pending: [HexRow] = []
        private var skipped = 0
        /// Unchanged rows still to show after the last change.
        private var trailing = 0

        init(old: [UInt8], new: [UInt8], context: Int, maxRows: Int) {
            self.old = old
            self.new = new
            self.context = max(0, context)
            self.maxRows = maxRows
        }

        mutating func append(_ cell: HexCell) {
            if cell.old != nil {
                if currentOld == nil { currentOld = oldPosition }
                oldPosition += 1
            }
            if cell.new != nil {
                if currentNew == nil { currentNew = newPosition }
                newPosition += 1
            }
            if cell.isChanged { changedBytes += 1 }
            current.append(cell)
            if current.count == HexDiffer.bytesPerRow { flushRow() }
        }

        /// `count` bytes that are equal on both sides, at the current positions.
        mutating func appendEqual(_ count: Int) {
            var remaining = count
            func equalCell(_ builder: Builder) -> HexCell {
                let byte = builder.old[builder.oldPosition]
                return HexCell(old: byte, new: byte)
            }
            // Finish the partly filled row, and show any rows owed as trailing context.
            while remaining > 0, !current.isEmpty || trailing > 0 {
                append(equalCell(self)); remaining -= 1
            }
            // Whole rows that can never be shown: count them without building them.
            let wholeRows = remaining / HexDiffer.bytesPerRow
            if wholeRows > context {
                let folded = wholeRows - context
                skipped += pending.count + folded
                pending.removeAll()
                oldPosition += folded * HexDiffer.bytesPerRow
                newPosition += folded * HexDiffer.bytesPerRow
                remaining -= folded * HexDiffer.bytesPerRow
            }
            while remaining > 0 {
                append(equalCell(self)); remaining -= 1
            }
        }

        /// Compares byte N with byte N. When the sizes differ, a mismatch triggers a search a little way ahead for
        /// where the files line up again, so one inserted or removed byte doesn't make everything after it differ.
        /// Returns true when it realigned at least once.
        mutating func appendByOffset(oldCount: Int, newCount: Int, resync: Bool) -> Bool {
            let oldEnd = oldPosition + oldCount
            let newEnd = newPosition + newCount
            var realigned = false
            var sinceAttempt = Int.max
            while oldPosition < oldEnd, newPosition < newEnd, !truncated {
                if old[oldPosition] == new[newPosition] {
                    var run = 0
                    while oldPosition + run < oldEnd, newPosition + run < newEnd,
                          old[oldPosition + run] == new[newPosition + run] { run += 1 }
                    if run >= HexDiffer.bytesPerRow * 4 {
                        appendEqual(run)
                    } else {
                        for _ in 0 ..< run { append(HexCell(old: old[oldPosition], new: new[newPosition])) }
                    }
                    sinceAttempt = Int.max
                    continue
                }
                if resync, sinceAttempt >= HexDiffer.bytesPerRow,
                   let shift = findResync(oldEnd: oldEnd, newEnd: newEnd) {
                    realigned = true
                    if shift > 0 {
                        for _ in 0 ..< shift { append(HexCell(old: nil, new: new[newPosition])) }
                    } else {
                        for _ in 0 ..< -shift { append(HexCell(old: old[oldPosition], new: nil)) }
                    }
                    sinceAttempt = Int.max
                    continue
                }
                if sinceAttempt == Int.max { sinceAttempt = 0 }
                append(HexCell(old: old[oldPosition], new: new[newPosition]))
                sinceAttempt += 1
            }
            while oldPosition < oldEnd, !truncated { append(HexCell(old: old[oldPosition], new: nil)) }
            while newPosition < newEnd, !truncated { append(HexCell(old: nil, new: new[newPosition])) }
            return realigned
        }

        /// The smallest shift (positive: bytes inserted in new, negative: bytes removed from old) after which
        /// the next bytes match again, looking at most `HexDiffer.resyncDistance` bytes ahead.
        private func findResync(oldEnd: Int, newEnd: Int) -> Int? {
            let window = min(HexDiffer.resyncWindow, oldEnd - oldPosition, newEnd - newPosition)
            guard window >= 4 else { return nil }
            func matches(_ o: Int, _ n: Int) -> Bool {
                guard o + window <= oldEnd, n + window <= newEnd else { return false }
                for k in 0 ..< window where old[o + k] != new[n + k] { return false }
                return true
            }
            for distance in 1 ... HexDiffer.resyncDistance {
                if matches(oldPosition, newPosition + distance) { return distance }
                if matches(oldPosition + distance, newPosition) { return -distance }
            }
            return nil
        }

        /// Matches the two middles byte by byte, pairing removed bytes with the inserted bytes that replaced them.
        mutating func appendAligned(_ a: [UInt8], _ b: [UInt8]) {
            var removed = Set<Int>()
            var inserted = Set<Int>()
            if a.isEmpty {
                inserted = Set(b.indices)
            } else if b.isEmpty {
                removed = Set(a.indices)
            } else {
                for change in b.difference(from: a) {
                    switch change {
                    case let .remove(offset, _, _): removed.insert(offset)
                    case let .insert(offset, _, _): inserted.insert(offset)
                    }
                }
            }
            var i = 0
            var j = 0
            while i < a.count || j < b.count, !truncated {
                var dels: [UInt8] = []
                var ins: [UInt8] = []
                while i < a.count, removed.contains(i) { dels.append(a[i]); i += 1 }
                while j < b.count, inserted.contains(j) { ins.append(b[j]); j += 1 }
                for k in 0 ..< max(dels.count, ins.count) {
                    append(HexCell(old: k < dels.count ? dels[k] : nil, new: k < ins.count ? ins[k] : nil))
                }
                var run = 0
                while i + run < a.count, j + run < b.count, !removed.contains(i + run), !inserted.contains(j + run) { run += 1 }
                if run > 0 {
                    appendEqual(run)
                    i += run
                    j += run
                } else if dels.isEmpty, ins.isEmpty {
                    break
                }
            }
        }

        mutating func finish() {
            flushRow()
            skipped += pending.count
            pending.removeAll()
            if skipped > 0, !truncated { lines.append(.skipped(rows: skipped)) }
            skipped = 0
        }

        private mutating func flushRow() {
            guard !current.isEmpty else { return }
            let row = HexRow(oldOffset: currentOld, newOffset: currentNew, cells: current)
            current.removeAll(keepingCapacity: true)
            currentOld = nil
            currentNew = nil
            guard !truncated else { return }

            if row.hasChanges {
                if skipped > 0 { lines.append(.skipped(rows: skipped)); skipped = 0 }
                for held in pending { emit(held) }
                pending.removeAll()
                emit(row)
                trailing = context
            } else if trailing > 0 {
                emit(row)
                trailing -= 1
            } else {
                pending.append(row)
                if pending.count > context {
                    pending.removeFirst()
                    skipped += 1
                }
            }
        }

        private mutating func emit(_ row: HexRow) {
            guard emittedRows < maxRows else { truncated = true; return }
            lines.append(.row(row))
            emittedRows += 1
        }
    }
}
