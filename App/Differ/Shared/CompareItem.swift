import DifferKit
import Foundation

/// One entry in a comparison's sidebar: a file pair, a pasted text pair, or a file from a patch.
struct CompareItem: Identifiable, Hashable, Sendable {
    enum Payload: Hashable, Sendable {
        /// Two files on disk; either may be missing (added or deleted in a folder comparison).
        case files(old: URL?, new: URL?, oldName: String, newName: String)
        /// Two texts held in memory.
        case texts(old: String, new: String, oldName: String, newName: String)
        /// A file section read from a patch: already diffed, can't be re-diffed.
        case patch(FileDiff)
    }

    let id: String
    let title: String
    let status: FileStatus
    let payload: Payload
}
