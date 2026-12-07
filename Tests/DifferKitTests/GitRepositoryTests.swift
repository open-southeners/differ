import Foundation
import Testing
@testable import DifferKit

@Suite("Git repository")
struct GitRepositoryTests {
    let root: URL
    let repository: GitRepository

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "differ-git-\(UUID().uuidString)")
        self.root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.git(root, "init", "-q", "-b", "main")
        try Self.write(root, "a.txt", "one\n")
        try Self.write(root, "src/b.txt", "two\n")
        try Self.write(root, "gone.txt", "bye\n")
        try Self.write(root, ".gitignore", "ignored.log\n")
        try Self.git(root, "add", ".")
        try Self.git(root, "commit", "-qm", "first")
        try Self.git(root, "checkout", "-qb", "feature")
        try Self.write(root, "a.txt", "ONE\n")
        try Self.write(root, "new.txt", "new\n")
        try FileManager.default.removeItem(at: root.appending(path: "gone.txt"))
        try Self.git(root, "add", "-A")
        try Self.git(root, "commit", "-qm", "second")
        repository = try GitRepository(containing: root.appending(path: "src"))
    }

    func git(_ arguments: String...) throws { try Self.git(root, arguments) }
    func write(_ path: String, _ text: String) throws { try Self.write(root, path, text) }

    static func git(_ root: URL, _ arguments: String...) throws { try git(root, arguments) }

    static func git(_ root: URL, _ arguments: [String]) throws {
        _ = try GitRepository.git(["-c", "user.name=t", "-c", "user.email=t@t"] + arguments, in: root)
    }

    static func write(_ root: URL, _ path: String, _ text: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func statuses(_ old: GitRevision, _ new: GitRevision) throws -> [String: FileStatus] {
        let entries = try repository.compare(old, new, cache: root.appending(path: ".cache-\(UUID().uuidString)"))
        return Dictionary(uniqueKeysWithValues: entries.map { ($0.relativePath, $0.status) })
    }

    @Test func findsTheTopFolder() {
        #expect(repository.root.resolvingSymlinksInPath().path == root.resolvingSymlinksInPath().path)
        #expect(repository.currentBranch() == "feature")
    }

    @Test func comparesTwoCommits() throws {
        #expect(try statuses(.commit("main"), .commit("feature")) == [
            ".gitignore": .unchanged, "a.txt": .modified, "gone.txt": .deleted, "new.txt": .added, "src/b.txt": .unchanged,
        ])
    }

    @Test func comparesACommitWithTheWorkingTree() throws {
        try write("src/b.txt", "TWO\n")
        try write("untracked.txt", "u\n")
        try write("ignored.log", "x\n")
        let result = try statuses(.commit("feature"), .workingTree)
        #expect(result["src/b.txt"] == .modified)
        #expect(result["untracked.txt"] == .added)
        #expect(result["a.txt"] == .unchanged)
        #expect(result["ignored.log"] == nil)
    }

    @Test func readsBranchNamesThatLookLikeOptions() throws {
        try git("update-ref", "refs/heads/--output=x", "feature")
        try write("src/b.txt", "TWO\n")
        let result = try statuses(.commit("--output=x"), .workingTree)
        #expect(result["src/b.txt"] == .modified)
        #expect(try statuses(.commit("--output=x"), .commit("feature")).values.allSatisfy { $0 == .unchanged })
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "x").path))
    }

    @Test func comparesStagedWithTheWorkingTree() throws {
        try write("a.txt", "staged\n")
        try git("add", "a.txt")
        try write("a.txt", "on disk\n")
        #expect(try statuses(.commit("HEAD"), .staged)["a.txt"] == .modified)
        #expect(try statuses(.staged, .workingTree)["a.txt"] == .modified)
        #expect(try statuses(.staged, .workingTree)["src/b.txt"] == .unchanged)
    }

    @Test func readsFileContentsOnlyWhenAsked() throws {
        let entries = try repository.compare(.commit("main"), .workingTree, cache: root.appending(path: ".cache"))
        let entry = try #require(entries.first { $0.relativePath == "a.txt" })
        let old = try #require(entry.oldURL)
        #expect(!FileManager.default.fileExists(atPath: old.path))
        try LazyFiles.shared.materialize(old)
        #expect(try String(contentsOf: old, encoding: .utf8) == "one\n")
        #expect(entry.newURL?.path.hasSuffix("/a.txt") == true)
    }

    @Test func listsBranchesAndCommits() throws {
        try git("tag", "v1", "main")
        let refs = try repository.refs()
        #expect(refs.contains { $0.kind == .branch && $0.name == "main" })
        #expect(refs.contains { $0.kind == .tag && $0.name == "v1" })
        #expect(try repository.recentCommits().map(\.subject) == ["second", "first"])
    }

    @Test func refusesAFolderOutsideARepository() {
        #expect(throws: GitError.self) { try GitRepository(containing: FileManager.default.temporaryDirectory) }
    }
}

@Suite("Git repository paths")
struct GitRepositoryPathTests {
    @Test func refusesPathsThatLeaveTheirFolder() {
        for path in ["a.txt", "dir/b.txt", ".gitignore", "..dots/c"] {
            #expect(GitRepository.isSafe(path))
        }
        for path in ["../x", "a/../../x", "/etc/x", "a//b", "./a", "a/."] {
            #expect(!GitRepository.isSafe(path))
        }
    }
}
