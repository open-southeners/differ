import Foundation

public enum GitError: Error, LocalizedError {
    case notARepository(String)
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case let .notARepository(name): "“\(name)” isn't inside a git repository."
        case let .failed(message): message
        }
    }
}

/// A git repository, read through the `git` command.
public struct GitRepository: Sendable, Hashable {
    /// The top folder of the working tree.
    public let root: URL

    public var name: String { root.lastPathComponent }

    /// The repository containing `url`, a file or folder anywhere inside it.
    public init(containing url: URL) throws {
        let folder = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true ? url : url.deletingLastPathComponent()
        guard let top = try? Self.git(["rev-parse", "--show-toplevel"], in: folder).text, !top.isEmpty else {
            throw GitError.notARepository(url.lastPathComponent)
        }
        root = URL(filePath: top, directoryHint: .isDirectory)
    }

    // MARK: Refs

    /// The checked-out branch, or nil when HEAD is detached.
    public func currentBranch() -> String? {
        try? run(["symbolic-ref", "--short", "-q", "HEAD"]).text.nilIfEmpty
    }

    /// Local branches, remote branches and tags, most recently changed first.
    public func refs() throws -> [GitRef] {
        let output = try run([
            "for-each-ref", "--sort=-committerdate",
            "--format=%(refname)%1f%(refname:short)%1f%(objectname:short)%1f%(committerdate:relative)%1f%(subject)",
            "refs/heads", "refs/remotes", "refs/tags",
        ]).text
        return output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 5, !fields[0].hasSuffix("/HEAD") else { return nil }
            let kind: GitRef.Kind = fields[0].hasPrefix("refs/heads/") ? .branch
                : fields[0].hasPrefix("refs/remotes/") ? .remoteBranch : .tag
            return GitRef(kind: kind, name: fields[1], shortHash: fields[2], subject: fields[4], date: fields[3])
        }
    }

    /// The latest commits on the current branch.
    public func recentCommits(limit: Int = 50) throws -> [GitRef] {
        let output = try run(["log", "-n", String(limit), "--format=%h%x1f%cr%x1f%s"]).text
        return output.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 3 else { return nil }
            return GitRef(kind: .commit, name: fields[0], shortHash: fields[0], subject: fields[2], date: fields[1])
        }
    }

    // MARK: Comparing revisions

    /// Every file at either revision, with its status from `old` to `new`. Contents are read from git only when
    /// a view opens them: each file gets a path under `cache` that's written on first read (see `LazyFiles`),
    /// or its real path for the working tree.
    public func compare(_ old: GitRevision, _ new: GitRevision, cache: URL) throws -> [FolderEntry] {
        let oldFiles = try files(at: old).filter { Self.isSafe($0.key) }
        let newFiles = try files(at: new).filter { Self.isSafe($0.key) }
        let changed = try changedPaths(old, new, oldFiles: oldFiles, newFiles: newFiles)
        let paths = Set(oldFiles.keys).union(newFiles.keys).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return try paths.map { path in
            let a = oldFiles[path]
            let b = newFiles[path]
            let status: FileStatus = a == nil ? .added : b == nil ? .deleted : changed.contains(path) ? .modified : .unchanged
            return FolderEntry(
                relativePath: path,
                oldURL: try a.map { try url(for: $0, path: path, side: "old", cache: cache) },
                newURL: try b.map { try url(for: $0, path: path, side: "new", cache: cache) },
                status: status
            )
        }
    }

    /// Where a file's content comes from.
    enum FileSource: Hashable {
        case blob(String)
        case disk
    }

    /// Whether a path from git stays inside the folder it's placed in. A crafted repository can hold tree
    /// entries such as `../x`, which would otherwise be written outside the cache when opened.
    static func isSafe(_ path: String) -> Bool {
        !path.hasPrefix("/") && !path.split(separator: "/", omittingEmptySubsequences: false)
            .contains { $0.isEmpty || $0 == "." || $0 == ".." }
    }

    func url(for source: FileSource, path: String, side: String, cache: URL) throws -> URL {
        let base = (source == .disk ? root : cache.appending(path: side)).standardizedFileURL
        let url = base.appending(path: path).standardizedFileURL
        guard url.path.hasPrefix(base.path + "/") else { throw GitError.failed("Unsafe path in repository: \(path)") }
        switch source {
        case .disk:
            return url
        case let .blob(hash):
            let root = root
            LazyFiles.shared.register(url) { try Self.git(["cat-file", "blob", hash], in: root).data }
            return url
        }
    }

    /// Path → where its content lives, for every file at a revision.
    func files(at revision: GitRevision) throws -> [String: FileSource] {
        var result: [String: FileSource] = [:]
        switch revision {
        case let .commit(name):
            // `mode type hash<TAB>path`; submodules (type commit) are skipped.
            for record in try run(["ls-tree", "-r", "-z", "--end-of-options", name]).nulRecords {
                guard let tab = record.firstIndex(of: "\t") else { continue }
                let meta = record[..<tab].split(separator: " ")
                guard meta.count == 3, meta[1] == "blob" else { continue }
                result[String(record[record.index(after: tab)...])] = .blob(String(meta[2]))
            }
        case .staged:
            // `mode hash stage<TAB>path`; during a conflict, our side (stage 2) stands for the file.
            for record in try run(["ls-files", "-s", "-z"]).nulRecords {
                guard let tab = record.firstIndex(of: "\t") else { continue }
                let meta = record[..<tab].split(separator: " ")
                guard meta.count == 3, meta[0] != "160000", meta[2] == "0" || meta[2] == "2" else { continue }
                result[String(record[record.index(after: tab)...])] = .blob(String(meta[1]))
            }
        case .workingTree:
            for path in try run(["ls-files", "-z", "-co", "--exclude-standard", "--deduplicate"]).nulRecords {
                var isFolder: ObjCBool = false
                // Tracked files deleted on disk are still listed; submodules show up as folders.
                guard FileManager.default.fileExists(atPath: root.appending(path: path).path, isDirectory: &isFolder),
                      !isFolder.boolValue else { continue }
                result[path] = .disk
            }
        }
        return result
    }

    /// Paths present on both sides whose contents differ.
    func changedPaths(_ old: GitRevision, _ new: GitRevision,
                      oldFiles: [String: FileSource], newFiles: [String: FileSource]) throws -> Set<String> {
        switch (old, new) {
        case (.workingTree, .workingTree):
            return []
        case (.workingTree, let other), (let other, .workingTree):
            // `git diff` compares a commit, or with no revision the staged files, against the working tree.
            var arguments = ["diff", "--no-renames", "--name-only", "-z"]
            if case let .commit(name) = other { arguments += ["--end-of-options", name] }
            return Set(try run(arguments).nulRecords)
        default:
            // Both sides have blob hashes: equal hashes, equal contents.
            return Set(oldFiles.keys.filter { path in
                guard case let .blob(a) = oldFiles[path], case let .blob(b) = newFiles[path] else { return false }
                return a != b
            })
        }
    }

    // MARK: Running git

    func run(_ arguments: [String]) throws -> GitOutput {
        try Self.git(arguments, in: root)
    }

    static func git(_ arguments: [String], in folder: URL) throws -> GitOutput {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        // `core.fsmonitor` in a repository's own config names a program that git runs while listing files;
        // turned off so comparing a repository someone else made can't run anything from it.
        process.arguments = ["-C", folder.path, "-c", "core.quotepath=off", "-c", "core.fsmonitor=false"] + arguments
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        // Read before waiting, so a large output can't fill the pipe and stall git.
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw GitError.failed(message.isEmpty ? "git \(arguments.first ?? "") failed." : message)
        }
        return GitOutput(data: data)
    }
}

struct GitOutput {
    let data: Data

    var text: String {
        String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// NUL-separated records, as `-z` prints them.
    var nulRecords: [String] {
        data.split(separator: 0).map { String(decoding: $0, as: UTF8.self) }
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
