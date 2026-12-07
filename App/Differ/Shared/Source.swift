import Foundation

/// One side of a comparison: a file or folder on disk, or text typed or pasted in.
enum Source: Hashable, Sendable {
    /// `name` replaces the file name where the comparison names this side, as for git's temporary copies.
    case file(URL, name: String? = nil)
    case text(String)

    var displayName: String {
        switch self {
        case let .file(url, name): name ?? url.lastPathComponent
        case .text: String(localized: "Pasted text")
        }
    }

    var url: URL? {
        if case let .file(url, _) = self { url } else { nil }
    }

    var isEmpty: Bool {
        if case let .text(text) = self { text.isEmpty } else { false }
    }
}
