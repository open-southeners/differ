import Foundation

/// One file found in either of two compared folders.
public struct FolderEntry: Sendable, Hashable, Identifiable {
    public var id: String { relativePath }
    public var relativePath: String
    public var oldURL: URL?
    public var newURL: URL?
    public var status: FileStatus

    public init(relativePath: String, oldURL: URL?, newURL: URL?, status: FileStatus) {
        self.relativePath = relativePath
        self.oldURL = oldURL
        self.newURL = newURL
        self.status = status
    }
}

public struct FolderCompareOptions: Sendable, Hashable {
    /// Names skipped wherever they appear.
    public var ignoredNames: Set<String>
    public var includeHidden: Bool
    public var includeUnchanged: Bool

    public init(
        ignoredNames: Set<String> = [".git", ".DS_Store", "node_modules", ".build", "DerivedData"],
        includeHidden: Bool = false,
        includeUnchanged: Bool = false
    ) {
        self.ignoredNames = ignoredNames
        self.includeHidden = includeHidden
        self.includeUnchanged = includeUnchanged
    }
}

/// Matches files in two folders by relative path and tells which were added, removed or changed.
public enum FolderComparer {
    public static func compare(old: URL, new: URL, options: FolderCompareOptions = .init()) throws -> [FolderEntry] {
        let oldFiles = try files(in: old, options: options)
        let newFiles = try files(in: new, options: options)
        let paths = Set(oldFiles.keys).union(newFiles.keys).sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
        var entries: [FolderEntry] = []
        for path in paths {
            let a = oldFiles[path]
            let b = newFiles[path]
            let status: FileStatus
            switch (a, b) {
            case (nil, _?): status = .added
            case (_?, nil): status = .deleted
            case let (a?, b?): status = try sameContents(a, b) ? .unchanged : .modified
            default: continue
            }
            if status == .unchanged, !options.includeUnchanged { continue }
            entries.append(FolderEntry(relativePath: path, oldURL: a, newURL: b, status: status))
        }
        return entries
    }

    static func files(in root: URL, options: FolderCompareOptions) throws -> [String: URL] {
        let root = root.standardizedFileURL.resolvingSymlinksInPath()
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey, .isHiddenKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: keys,
            options: options.includeHidden ? [] : [.skipsHiddenFiles]
        ) else { return [:] }

        var result: [String: URL] = [:]
        let base = root.path.hasSuffix("/") ? root.path : root.path + "/"
        for case let url as URL in enumerator {
            if options.ignoredNames.contains(url.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }
            let values = try url.resourceValues(forKeys: Set(keys))
            // A link to a file counts as that file: `git difftool --dir-diff` links working-tree files into its
            // temporary folder. Links to folders aren't followed.
            let isFile = values.isRegularFile == true
                || (values.isSymbolicLink == true
                    && (try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true)
            guard isFile else { continue }
            // Resolve only the folder part, so the relative path is the link's own, not its target's.
            let path = url.deletingLastPathComponent().resolvingSymlinksInPath().appending(path: url.lastPathComponent).path
            guard path.hasPrefix(base) else { continue }
            result[String(path.dropFirst(base.count))] = url
        }
        return result
    }

    static func sameContents(_ a: URL, _ b: URL) throws -> Bool {
        let sizeA = try a.resourceValues(forKeys: [.fileSizeKey]).fileSize
        let sizeB = try b.resourceValues(forKeys: [.fileSizeKey]).fileSize
        if sizeA != sizeB { return false }
        let handleA = try FileHandle(forReadingFrom: a)
        let handleB = try FileHandle(forReadingFrom: b)
        defer { try? handleA.close(); try? handleB.close() }
        while true {
            let chunkA = try handleA.read(upToCount: 1 << 16) ?? Data()
            let chunkB = try handleB.read(upToCount: 1 << 16) ?? Data()
            if chunkA != chunkB { return false }
            if chunkA.isEmpty { return true }
        }
    }
}
