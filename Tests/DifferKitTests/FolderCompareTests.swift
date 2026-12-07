import Foundation
import Testing
@testable import DifferKit

@Suite("Folder comparison")
struct FolderCompareTests {
    @Test func followsLinksToFiles() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "differ-folder-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let old = root.appending(path: "left")
        let new = root.appending(path: "right")
        let work = root.appending(path: "work")
        for folder in [old, new, work] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data("one\n".utf8).write(to: old.appending(path: "a.txt"))
        try Data("two\n".utf8).write(to: work.appending(path: "a.txt"))
        try Data("new\n".utf8).write(to: work.appending(path: "b.txt"))
        // As `git difftool --dir-diff` lays out the working-tree side.
        try FileManager.default.createSymbolicLink(at: new.appending(path: "a.txt"), withDestinationURL: work.appending(path: "a.txt"))
        try FileManager.default.createSymbolicLink(at: new.appending(path: "b.txt"), withDestinationURL: work.appending(path: "b.txt"))
        try FileManager.default.createSymbolicLink(at: new.appending(path: "dir"), withDestinationURL: work)

        let entries = try FolderComparer.compare(old: old, new: new)
        let byPath = Dictionary(uniqueKeysWithValues: entries.map { ($0.relativePath, $0.status) })
        #expect(byPath == ["a.txt": .modified, "b.txt": .added])
    }
}
