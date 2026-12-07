import Foundation

/// One side of a comparison: a file or folder on disk, or text typed or pasted in.
enum Source: Hashable, Sendable {
    case file(URL)
    case text(String)

    var displayName: String {
        switch self {
        case let .file(url): url.lastPathComponent
        case .text: String(localized: "Pasted text")
        }
    }

    var url: URL? {
        if case let .file(url) = self { url } else { nil }
    }

    var isEmpty: Bool {
        if case let .text(text) = self { text.isEmpty } else { false }
    }
}
