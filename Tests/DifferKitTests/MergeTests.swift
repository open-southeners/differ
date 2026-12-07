import Testing
@testable import DifferKit

@Suite("Three-way merge")
struct MergeTests {
    func kinds(_ chunks: [MergeChunk]) -> [MergeChunk.Kind] { chunks.map(\.kind) }

    func merged(_ chunks: [MergeChunk]) -> String? {
        var text = ""
        for chunk in chunks {
            guard let lines = chunk.automaticResult else { return nil }
            text += lines.joined()
        }
        return text
    }

    @Test func nonOverlappingChangesMergeCleanly() {
        let base = "a\nb\nc\nd\ne\n"
        let ours = "a\nB\nc\nd\ne\n"
        let theirs = "a\nb\nc\nd\nE\nf\n"
        let chunks = ThreeWayMerge.merge(base: base, ours: ours, theirs: theirs)
        #expect(kinds(chunks) == [.unchanged, .ours, .unchanged, .theirs])
        #expect(merged(chunks) == "a\nB\nc\nd\nE\nf\n")
    }

    @Test func sameChangeOnBothSidesIsNotAConflict() {
        let chunks = ThreeWayMerge.merge(base: "x\ny\n", ours: "x\nY\n", theirs: "x\nY\n")
        #expect(kinds(chunks) == [.unchanged, .both])
        #expect(merged(chunks) == "x\nY\n")
    }

    @Test func differentChangesToTheSameLinesConflict() {
        let chunks = ThreeWayMerge.merge(base: "one\ntwo\nthree\n", ours: "one\nTWO\nthree\n", theirs: "one\n2\nthree\n")
        #expect(kinds(chunks) == [.unchanged, .conflict, .unchanged])
        #expect(chunks[1].base == ["two\n"])
        #expect(chunks[1].ours == ["TWO\n"])
        #expect(chunks[1].theirs == ["2\n"])
        #expect(merged(chunks) == nil)
    }

    @Test func insertionsAtTheSameSpotConflict() {
        let chunks = ThreeWayMerge.merge(base: "a\nb\n", ours: "a\nours\nb\n", theirs: "a\ntheirs\nb\n")
        #expect(kinds(chunks) == [.unchanged, .conflict, .unchanged])
        #expect(chunks[1].base.isEmpty)
    }

    @Test func emptyBaseWhenBothAdded() {
        let chunks = ThreeWayMerge.merge(base: "", ours: "x\n", theirs: "y\n")
        #expect(kinds(chunks) == [.conflict])
    }

    @Test func keepsLineEndingsAndMissingFinalNewline() {
        let chunks = ThreeWayMerge.merge(base: "a\r\nb", ours: "a\r\nb", theirs: "a\r\nb\r\nc")
        #expect(merged(chunks) == "a\r\nb\r\nc")
    }

    @Test func deletionOnOneSideMerges() {
        let chunks = ThreeWayMerge.merge(base: "a\nb\nc\n", ours: "a\nc\n", theirs: "a\nb\nc\nd\n")
        #expect(merged(chunks) == "a\nc\nd\n")
    }

    @Test func conflictMarkersLookLikeGits() {
        let chunk = MergeChunk(id: 0, kind: .conflict, base: [], ours: ["x\n"], theirs: ["y"])
        #expect(ThreeWayMerge.conflictMarkers(chunk, oursName: "HEAD", theirsName: "feature")
            == "<<<<<<< HEAD\nx\n=======\ny\n>>>>>>> feature\n")
    }
}
