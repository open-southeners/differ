import CoreGraphics
import Foundation
import Testing
@testable import DifferKit

@Suite("Text diff")
struct TextDiffTests {
    @Test func identicalTextsHaveNoHunks() {
        #expect(TextDiffer.diff(old: "a\nb\n", new: "a\nb\n").isEmpty)
    }

    @Test func singleChangeWithContext() {
        let old = (1 ... 10).map { "line \($0)" }.joined(separator: "\n") + "\n"
        let new = old.replacingOccurrences(of: "line 5\n", with: "line five\n")
        let hunks = TextDiffer.diff(old: old, new: new)
        #expect(hunks.count == 1)
        let hunk = hunks[0]
        #expect(hunk.header == "@@ -2,7 +2,7 @@")
        #expect(hunk.lines.filter { $0.kind == .removed }.map(\.text) == ["line 5"])
        #expect(hunk.lines.filter { $0.kind == .added }.map(\.text) == ["line five"])
    }

    @Test func distantChangesMakeSeparateHunks() {
        let old = (1 ... 30).map { "\($0)" }.joined(separator: "\n") + "\n"
        let new = old.replacingOccurrences(of: "\n3\n", with: "\nthree\n")
            .replacingOccurrences(of: "\n27\n", with: "\ntwenty-seven\n")
        #expect(TextDiffer.diff(old: old, new: new).count == 2)
    }

    @Test func emptyOldSideUsesZeroStart() {
        let hunks = TextDiffer.diff(old: "", new: "a\nb\n")
        #expect(hunks.first?.header == "@@ -0,0 +1,2 @@")
    }

    @Test func ignoreWhitespaceAndCase() {
        let options = TextDiffOptions(ignoreWhitespace: true, ignoreCase: true)
        #expect(TextDiffer.diff(old: "Hello  World\n", new: "hello world\n", options: options).isEmpty)
        #expect(!TextDiffer.diff(old: "Hello World\n", new: "hello world\n").isEmpty)
    }

    @Test func crlfIgnoredByDefault() {
        #expect(TextDiffer.diff(old: "a\r\nb\r\n", new: "a\nb\n").isEmpty)
    }

    @Test func missingFinalNewlineIsAChange() {
        let hunks = TextDiffer.diff(old: "a\nb", new: "a\nb\n")
        #expect(hunks.count == 1)
        let removed = hunks[0].lines.first { $0.kind == .removed }
        #expect(removed?.text == "b")
        #expect(removed?.missingNewline == true)
    }

    @Test func inlineHighlightsMarkChangedWord() {
        let hunks = TextDiffer.diff(old: "let value = 1\n", new: "let value = 2\n")
        let removed = hunks[0].lines.first { $0.kind == .removed }!
        let added = hunks[0].lines.first { $0.kind == .added }!
        #expect(removed.inlineChanges == [12 ..< 13])
        #expect(added.inlineChanges == [12 ..< 13])
    }

    @Test func unrelatedLinesGetNoInlineHighlights() {
        let hunks = TextDiffer.diff(old: "completely different\n", new: "xyz 123 !!\n")
        #expect(hunks[0].lines.allSatisfy { $0.inlineChanges.isEmpty })
    }

    @Test func sideBySidePairsReplacements() {
        let hunk = TextDiffer.diff(old: "a\nb\nc\n", new: "a\nB\nX\nc\n")[0]
        let rows = hunk.sideBySideRows
        #expect(rows.count == 4)
        #expect(rows[1].left?.text == "b" && rows[1].right?.text == "B")
        #expect(rows[2].left == nil && rows[2].right?.text == "X")
    }
}

@Suite("Unified diff round trip")
struct UnifiedDiffTests {
    @Test func writeThenParse() throws {
        let file = TextDiffer.fileDiff(
            old: "one\ntwo\nthree\n", new: "one\n2\nthree\nfour",
            oldPath: "notes.txt", newPath: "notes.txt"
        )
        let text = UnifiedDiffWriter.write(file)
        #expect(text.contains("\\ No newline at end of file"))
        let parsed = try UnifiedDiffParser.parse(text)
        #expect(parsed.files.count == 1)
        let back = parsed.files[0]
        #expect(back.oldPath == "notes.txt")
        #expect(back.status == .modified)
        #expect(back.additions == file.additions)
        #expect(back.deletions == file.deletions)
        #expect(back.hunks.map(\.header) == file.hunks.map(\.header))
        #expect(back.hunks[0].lines.last?.missingNewline == true)
    }

    @Test func patchAppliesWithSystemPatchTool() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let old = (1 ... 40).map { "row \($0)" }.joined(separator: "\n") + "\n"
        let new = old.replacingOccurrences(of: "row 7\n", with: "row seven\nrow 7b\n")
            .replacingOccurrences(of: "row 30\n", with: "")
        try old.write(to: dir.appendingPathComponent("f.txt"), atomically: true, encoding: .utf8)
        let patch = UnifiedDiffWriter.write(TextDiffer.fileDiff(old: old, new: new, oldPath: "f.txt", newPath: "f.txt"))
        try patch.write(to: dir.appendingPathComponent("p.diff"), atomically: true, encoding: .utf8)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/patch")
        process.arguments = ["-p1", "-s", "-i", "p.diff"]
        process.currentDirectoryURL = dir
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
        #expect(try String(contentsOf: dir.appendingPathComponent("f.txt"), encoding: .utf8) == new)
    }

    @Test func parsesGitOutputWithRenamesBinaryAndNewFiles() throws {
        let text = """
        diff --git a/src/app.swift b/src/app.swift
        index 83db48f..bf269f4 100644
        --- a/src/app.swift
        +++ b/src/app.swift
        @@ -1,3 +1,3 @@ struct App {
         let a = 1
        --- not a header, a removed line
        +++ not a header, an added line
         let c = 3
        diff --git a/old name.txt b/new name.txt
        similarity index 100%
        rename from old name.txt
        rename to new name.txt
        diff --git a/logo.png b/logo.png
        index 1111111..2222222 100644
        Binary files a/logo.png and b/logo.png differ
        diff --git a/added.md b/added.md
        new file mode 100644
        index 0000000..e69de29
        --- /dev/null
        +++ b/added.md
        @@ -0,0 +1 @@
        +# Hello
        diff --git "a/caf\\303\\251.txt" "b/caf\\303\\251.txt"
        deleted file mode 100644
        --- "a/caf\\303\\251.txt"
        +++ /dev/null
        @@ -1 +0,0 @@
        -bye
        """
        let patch = try UnifiedDiffParser.parse(text)
        #expect(patch.files.count == 5)

        let modified = patch.files[0]
        #expect(modified.status == .modified)
        #expect(modified.hunks[0].section == "struct App {")
        #expect(modified.deletions == 1 && modified.additions == 1)
        #expect(modified.hunks[0].lines[1].text == "-- not a header, a removed line")

        #expect(patch.files[1].status == .renamed)
        #expect(patch.files[1].displayPath == "old name.txt → new name.txt")

        #expect(patch.files[2].isBinary)
        #expect(patch.files[2].primaryPath == "logo.png")

        #expect(patch.files[3].status == .added)
        #expect(patch.files[3].oldPath == nil)

        #expect(patch.files[4].status == .deleted)
        #expect(patch.files[4].oldPath == "café.txt")
    }

    @Test func parsesPlainDiffU() throws {
        let text = """
        --- old.txt\t2026-01-01 10:00:00.000000000 +0100
        +++ new.txt\t2026-01-02 10:00:00.000000000 +0100
        @@ -1,2 +1,2 @@
        -hello
        +hullo
         world
        """
        let patch = try UnifiedDiffParser.parse(text)
        #expect(patch.files[0].oldPath == "old.txt")
        #expect(patch.files[0].newPath == "new.txt")
        #expect(patch.files[0].status == .renamed)
    }

    @Test func rejectsNonDiffText() {
        #expect(throws: PatchParseError.notADiff) { try UnifiedDiffParser.parse("just some words") }
    }
}

@Suite("Content detection")
struct ContentTests {
    @Test func kinds() {
        #expect(ContentSniffer.kind(path: "a.png", data: nil) == .image)
        #expect(ContentSniffer.kind(path: "a.svg", data: nil) == .image)
        #expect(ContentSniffer.kind(path: "a.pdf", data: nil) == .pdf)
        #expect(ContentSniffer.kind(path: "a.swift", data: Data("let x = 1".utf8)) == .text)
        #expect(ContentSniffer.kind(path: "a.bin", data: Data([0, 1, 2])) == .binary)
    }

    @Test func decodesLatin1() {
        let data = "café".data(using: .isoLatin1)!
        #expect(TextDecoder.decode(data)?.text == "café")
    }
}

@Suite("Image diff")
struct ImageDiffTests {
    func solid(_ width: Int, _ height: Int, _ rgba: (UInt8, UInt8, UInt8, UInt8), dot: (Int, Int)? = nil) -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = rgba.0; pixels[i + 1] = rgba.1; pixels[i + 2] = rgba.2; pixels[i + 3] = rgba.3
        }
        if let dot {
            let i = (dot.1 * width + dot.0) * 4
            pixels[i] = 0; pixels[i + 1] = 0; pixels[i + 2] = 0
        }
        return ImageDiffer.makeImage(pixels, width: width, height: height)
    }

    @Test func identicalImages() {
        let image = solid(8, 8, (200, 100, 50, 255))
        let result = ImageDiffer.compare(image, image)
        #expect(result.isIdentical)
        #expect(result.changedBounds == nil)
    }

    @Test func findsChangedPixelAtTopLeftOrigin() {
        let a = solid(10, 6, (255, 255, 255, 255))
        let b = solid(10, 6, (255, 255, 255, 255), dot: (7, 1))
        let result = ImageDiffer.compare(a, b)
        #expect(result.changedPixels == 1)
        #expect(result.changedBounds == CGRect(x: 7, y: 1, width: 1, height: 1))
        #expect(result.maxDelta > 0.9)
    }

    @Test func sizeMismatchCountsExtraArea() {
        let a = solid(4, 4, (10, 10, 10, 255))
        let b = solid(4, 6, (10, 10, 10, 255))
        let result = ImageDiffer.compare(a, b)
        #expect(result.sizesDiffer)
        #expect(result.width == 4 && result.height == 6)
        #expect(result.changedPixels == 8)
        #expect(result.changedBounds == CGRect(x: 0, y: 4, width: 4, height: 2))
    }

    @Test func thresholdIgnoresFaintDifferences() {
        let a = solid(4, 4, (100, 100, 100, 255))
        let b = solid(4, 4, (103, 100, 100, 255))
        #expect(ImageDiffer.compare(a, b, options: ImageDiffOptions(threshold: 0.002)).changedPixels == 16)
        #expect(ImageDiffer.compare(a, b).changedPixels == 0)
    }
}

@Suite("Folder compare")
struct FolderTests {
    @Test func classifiesFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let a = root.appendingPathComponent("a"), b = root.appendingPathComponent("b")
        defer { try? FileManager.default.removeItem(at: root) }
        for dir in [a, b, a.appendingPathComponent("sub"), b.appendingPathComponent("sub")] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        try "same".write(to: a.appendingPathComponent("same.txt"), atomically: true, encoding: .utf8)
        try "same".write(to: b.appendingPathComponent("same.txt"), atomically: true, encoding: .utf8)
        try "v1".write(to: a.appendingPathComponent("sub/changed.txt"), atomically: true, encoding: .utf8)
        try "v2".write(to: b.appendingPathComponent("sub/changed.txt"), atomically: true, encoding: .utf8)
        try "x".write(to: a.appendingPathComponent("gone.txt"), atomically: true, encoding: .utf8)
        try "y".write(to: b.appendingPathComponent("new.txt"), atomically: true, encoding: .utf8)

        let entries = try FolderComparer.compare(old: a, new: b)
        let byPath = Dictionary(uniqueKeysWithValues: entries.map { ($0.relativePath, $0.status) })
        #expect(byPath == ["sub/changed.txt": .modified, "gone.txt": .deleted, "new.txt": .added])
    }
}
