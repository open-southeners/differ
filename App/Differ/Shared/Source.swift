import DifferKit
import Foundation

/// One side of a comparison: a file or folder on disk, text typed or pasted in, or a revision of a git repository.
enum Source: Hashable, Sendable {
    /// `name` replaces the file name where the comparison names this side, as for git's temporary copies.
    case file(URL, name: String? = nil)
    case text(String)
    case revision(GitRepository, GitRevision)

    var displayName: String {
        switch self {
        case let .file(url, name): name ?? url.lastPathComponent
        case .text: String(localized: "Pasted text")
        case let .revision(_, revision): revision.title
        }
    }

    var url: URL? {
        if case let .file(url, _) = self { url } else { nil }
    }

    var isEmpty: Bool {
        if case let .text(text) = self { text.isEmpty } else { false }
    }
}
