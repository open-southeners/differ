import Foundation

/// Something the app was asked to open: from the command line, a `differ://` link, or a file opened from Finder.
enum LaunchRequest: Codable, Hashable, Sendable {
    case compare(URL, URL)
    case patch(URL)
    /// From the `differ` tool: always a window, never a panel.
    case tool(ToolRequest)

    /// `Differ <left> <right>` compares two paths; `Differ <file.diff>` opens a patch.
    init?(arguments: [String]) {
        // Skip the executable and AppKit's own `-Key value` arguments (Xcode passes some).
        var paths: [String] = []
        var index = 1
        while index < arguments.count {
            let argument = arguments[index]
            if argument.hasPrefix("-") {
                index += 2
                continue
            }
            paths.append(argument)
            index += 1
        }
        let cwd = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory)
        let urls = paths.map { URL(filePath: $0, relativeTo: cwd).standardizedFileURL }
        switch urls.count {
        case 2: self = .compare(urls[0], urls[1])
        case 1: self = .patch(urls[0])
        default: return nil
        }
    }

    /// `differ://compare?left=/a&right=/b` (what the Finder Quick Action sends), or a patch file opened from Finder.
    init?(url: URL) {
        if url.isFileURL {
            self = .patch(url)
            return
        }
        if let request = ToolRequest(url: url) {
            self = .tool(request)
            return
        }
        guard url.scheme == "differ",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func path(_ name: String) -> URL? {
            items.first { $0.name == name }?.value.map { URL(filePath: $0) }
        }
        switch url.host() {
        case "compare":
            guard let left = path("left"), let right = path("right") else { return nil }
            self = .compare(left, right)
        case "patch":
            guard let file = path("file") else { return nil }
            self = .patch(file)
        default:
            return nil
        }
    }

    /// Compares two paths with the older one (by modification date) on the left, as an "old → new" diff reads.
    static func compareOlderFirst(_ a: URL, _ b: URL) -> LaunchRequest {
        func modified(_ url: URL) -> Date {
            (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
        }
        return modified(b) < modified(a) ? .compare(b, a) : .compare(a, b)
    }

    /// A short title for windows showing this request.
    var title: String {
        switch self {
        case let .compare(a, b): "\(a.lastPathComponent) ↔ \(b.lastPathComponent)"
        case let .patch(url): url.lastPathComponent
        case let .tool(request): request.title
        }
    }

    @MainActor
    func perform(in session: ComparisonSession) async {
        switch self {
        case let .compare(a, b): await session.compare(a, b)
        case let .patch(url): await session.openPatch(url)
        case let .tool(request):
            if request.isMerge {
                return // The merge view loads itself.
            } else if let revisions = request.revisions {
                await session.compare(repository: request.left, revisions.old, revisions.new)
            } else if let right = request.right {
                await session.compare(.file(request.left, name: request.leftName), .file(right, name: request.rightName))
            } else {
                await session.openPatch(request.left)
            }
        }
    }
}
