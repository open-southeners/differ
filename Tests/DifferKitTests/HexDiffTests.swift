import Foundation
import Testing
@testable import DifferKit

@Suite("Hex diff")
struct HexDiffTests {
    /// Pseudo-random, non-repeating bytes, so no shifted copy of one file matches the other by accident.
    func bytes(_ count: Int, seed: UInt64 = 0) -> Data {
        var state = seed &+ 0x9E37_79B9_7F4A_7C15
        return Data((0 ..< count).map { _ in
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return UInt8(truncatingIfNeeded: state >> 33)
        })
    }

    var rows: (HexDiff) -> [HexRow] {
        { diff in diff.lines.compactMap { if case let .row(row) = $0 { row } else { nil } } }
    }

    @Test func identicalFilesFoldEverything() {
        let data = bytes(1000)
        let diff = HexDiffer.compare(data, data)
        #expect(diff.isIdentical)
        #expect(diff.lines == [.skipped(rows: 63)])
    }

    @Test func overwrittenByteShowsItsRowWithContext() {
        let old = bytes(1600)
        var new = old
        new[800] = 0xFF
        let diff = HexDiffer.compare(old, new, context: 2)
        #expect(diff.alignment == .byOffset)
        #expect(diff.changedBytes == 1)
        let shown = rows(diff)
        #expect(shown.count == 5)
        #expect(shown[2].oldOffset == 800 && shown[2].newOffset == 800)
        #expect(shown[2].cells[0] == HexCell(old: old[800], new: 0xFF))
        #expect(diff.lines.first == .skipped(rows: 48))
        #expect(diff.lines.last == .skipped(rows: 47))
    }

    @Test func insertedBytesKeepTheRestAligned() {
        let old = bytes(4096)
        var new = old
        new.insert(contentsOf: [0xAA, 0xBB, 0xCC], at: 2000)
        let diff = HexDiffer.compare(old, new, context: 1)
        #expect(diff.alignment == .aligned)
        #expect(diff.changedBytes == 3)
        let shown = rows(diff)
        let changed = shown.filter(\.hasChanges)
        #expect(changed.count == 1)
        let inserted = changed[0].cells.filter { $0.old == nil }.compactMap(\.new)
        #expect(inserted == [0xAA, 0xBB, 0xCC])
        // After the insertion, old and new offsets differ by 3.
        if let last = shown.last, let o = last.oldOffset, let n = last.newOffset {
            #expect(n - o == 3)
        }
    }

    @Test func differentSizesWithLargeChangeCompareByOffset() {
        let old = bytes(20_000, seed: 1)
        let new = bytes(21_000, seed: 2)
        let diff = HexDiffer.compare(old, new)
        #expect(diff.alignment == .byOffset)
        #expect(diff.changedBytes >= 1000)
        let tail = rows(diff).last!
        #expect(tail.cells.allSatisfy { $0.old == nil })
    }

    @Test func truncatesHugeDifferences() {
        let diff = HexDiffer.compare(bytes(10_000, seed: 1), bytes(10_000, seed: 2), maxRows: 10)
        #expect(diff.truncated)
        #expect(rows(diff).count == 10)
    }

    @Test func emptyFiles() {
        #expect(HexDiffer.compare(Data(), Data()).lines.isEmpty)
        let added = HexDiffer.compare(Data(), Data([1, 2, 3]))
        #expect(added.changedBytes == 3)
        #expect(rows(added).first?.oldOffset == nil)
    }
}

@Suite("Hex diff resync")
struct HexResyncTests {
    @Test func insertionFarFromOtherChangeStaysAligned() {
        var old = Data((0 ..< 20_000).map { UInt8(truncatingIfNeeded: ($0 &* 7919) >> 3) })
        var new = old
        new.insert(contentsOf: [1, 2, 3, 4, 5], at: 1000)
        new[15_000] ^= 0xFF
        old[0] = old[0] // keep `old` mutable for clarity
        let diff = HexDiffer.compare(old, new)
        #expect(diff.alignment == .aligned)
        #expect(diff.changedBytes == 6)
    }

    @Test func removalIsFoundToo() {
        let old = Data((0 ..< 20_000).map { UInt8(truncatingIfNeeded: ($0 &* 7919) >> 3) })
        var new = old
        new.removeSubrange(2000 ..< 2010)
        new[12_000] ^= 0xFF
        let diff = HexDiffer.compare(old, new)
        #expect(diff.changedBytes == 11)
    }
}
