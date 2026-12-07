import DifferKit
import Foundation

enum ComparisonError: LocalizedError {
    case unreadable(String)
    case mismatchedKinds

    var errorDescription: String? {
        switch self {
        case let .unreadable(name): String(localized: "Couldn't read “\(name)”.")
        case .mismatchedKinds: String(localized: "A folder can only be compared with another folder, and a revision with another revision.")
        }
    }
}

/// Turns two sources, or a patch, into the items of a comparison. Runs off the main actor.
enum ComparisonBuilder {
    static func build(left: Source, right: Source) throws -> Comparison {
        if case let .revision(repository, old) = left, case let .revision(_, new) = right {
            return try build(repository: repository, old: old, new: new, sources: (left, right))
        }
        let title = left.displayName == right.displayName ? left.displayName : "\(left.displayName) ↔ \(right.displayName)"

        if let a = left.url, let b = right.url {
            let aIsFolder = isDirectory(a)
            let bIsFolder = isDirectory(b)
            if aIsFolder != bIsFolder { throw ComparisonError.mismatchedKinds }
            if aIsFolder {
                let entries = try FolderComparer.compare(old: a, new: b, options: FolderCompareOptions(includeUnchanged: true))
                let items = entries.filter { $0.status != .unchanged }.map {
                    CompareItem(
                        id: $0.relativePath, title: $0.relativePath, status: $0.status,
                        payload: .files(old: $0.oldURL, new: $0.newURL, oldName: $0.relativePath, newName: $0.relativePath)
                    )
                }
                let listing = FolderListing(leftName: left.displayName, rightName: right.displayName, entries: entries)
                return Comparison(title: title, items: items, sources: (left, right), folders: listing)
            }
            let oldName = left.displayName
            let newName = right.displayName
            let name = oldName == newName ? newName : "\(oldName) → \(newName)"
            let item = CompareItem(id: name, title: name, status: .modified, payload: .files(old: a, new: b, oldName: oldName, newName: newName))
            return Comparison(title: title, items: [item], sources: (left, right))
        }

        // At least one side is pasted text: compare as text.
        let oldText = try text(of: left)
        let newText = try text(of: right)
        let item = CompareItem(
            id: "text", title: title, status: .modified,
            payload: .texts(old: oldText, new: newText, oldName: left.displayName, newName: right.displayName)
        )
        return Comparison(title: title, items: [item], sources: (left, right))
    }

    /// Two revisions of a repository as two folders: every file listed, changed ones as items.
    static func build(repository: GitRepository, old: GitRevision, new: GitRevision, sources: (Source, Source)) throws -> Comparison {
        let cache = FileManager.default.temporaryDirectory.appending(path: "Differ/\(UUID().uuidString)")
        let entries = try repository.compare(old, new, cache: cache)
        let items = entries.filter { $0.status != .unchanged }.map {
            CompareItem(
                id: $0.relativePath, title: $0.relativePath, status: $0.status,
                payload: .files(old: $0.oldURL, new: $0.newURL, oldName: $0.relativePath, newName: $0.relativePath)
            )
        }
        let listing = FolderListing(leftName: old.title, rightName: new.title, entries: entries)
        return Comparison(title: "\(repository.name): \(old.title) ↔ \(new.title)", items: items, sources: sources, folders: listing)
    }

    static func build(patchText: String, title: String) throws -> Comparison {
        let patch = try UnifiedDiffParser.parse(patchText)
        let items = patch.files.enumerated().map { index, file in
            CompareItem(id: "\(index):\(file.id)", title: file.displayPath, status: file.status, payload: .patch(file))
        }
        return Comparison(title: title, items: items, sources: nil)
    }

    static func build(patchURL: URL) throws -> Comparison {
        let data = try Data(contentsOf: patchURL)
        guard let decoded = TextDecoder.decode(data) else { throw ComparisonError.unreadable(patchURL.lastPathComponent) }
        return try build(patchText: decoded.text, title: patchURL.lastPathComponent)
    }

    static func text(of source: Source) throws -> String {
        switch source {
        case let .text(text):
            return text
        case .revision:
            throw ComparisonError.mismatchedKinds
        case let .file(url, _):
            let data = try Data(contentsOf: url)
            guard let decoded = TextDecoder.decode(data) else { throw ComparisonError.unreadable(url.lastPathComponent) }
            return decoded.text
        }
    }

    static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }
}
