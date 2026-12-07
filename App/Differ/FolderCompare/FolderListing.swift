import DifferKit
import Foundation

/// The files of two compared folders, matched by relative path.
struct FolderListing: Sendable {
    var leftName: String
    var rightName: String
    var entries: [FolderEntry]

    /// Files in the left folder: changed, unchanged, or only on the left (`.deleted`).
    var leftFiles: [FolderEntry] { entries.filter { $0.oldURL != nil } }
    /// Files in the right folder: changed, unchanged, or only on the right (`.added`).
    var rightFiles: [FolderEntry] { entries.filter { $0.newURL != nil } }

    func entry(_ path: String?) -> FolderEntry? {
        guard let path else { return nil }
        return entries.first { $0.relativePath == path }
    }

    /// The file shown first: the first change, or the first file when nothing changed.
    var firstEntry: FolderEntry? {
        entries.first { $0.status != .unchanged } ?? entries.first
    }

    /// A comparison of any left file with any right file; either may be missing.
    func item(left leftPath: String?, right rightPath: String?) -> CompareItem? {
        let old = entry(leftPath)?.oldURL
        let new = entry(rightPath)?.newURL
        guard old != nil || new != nil else { return nil }
        let status: FileStatus = switch (old, new) {
        case (nil, _): .added
        case (_, nil): .deleted
        default: leftPath == rightPath ? entry(leftPath)?.status ?? .modified : .renamed
        }
        let oldName = leftPath ?? rightPath ?? ""
        let newName = rightPath ?? leftPath ?? ""
        return CompareItem(
            id: "\(leftPath ?? "")\u{0}\(rightPath ?? "")",
            title: oldName == newName ? newName : "\(oldName) → \(newName)",
            status: status,
            payload: .files(old: old, new: new, oldName: oldName, newName: newName)
        )
    }
}
