import Foundation

/// A comparison asked for by the `differ` command-line tool, as git and Tower run it. It opens in a window,
/// can name each side (git hands over temporary copies), and can be waited on until its window closes.
struct ToolRequest: Codable, Hashable, Sendable {
    var left: URL
    /// Nil to open `left` as a patch.
    var right: URL?
    var leftName: String?
    var rightName: String?
    /// Posted back with `ToolRequest.windowClosed` when the window closes, so a waiting tool can exit.
    var waitID: String?

    /// Distributed notification posted when a waited-on window closes; its object is the `waitID`.
    static let windowClosed = Notification.Name("com.unikia.differ.windowClosed")

    /// `differ://open?left=/a&right=/b&leftName=…&rightName=…&wait=…`
    init?(url: URL) {
        guard url.scheme == "differ", url.host() == "open",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }
        guard let left = value("left") else { return nil }
        self.left = URL(filePath: left)
        right = value("right").map { URL(filePath: $0) }
        leftName = value("leftName")
        rightName = value("rightName")
        waitID = value("wait")
    }

    var title: String {
        guard let right else { return leftName ?? left.lastPathComponent }
        let a = leftName ?? left.lastPathComponent
        let b = rightName ?? right.lastPathComponent
        return a == b ? a : "\(a) ↔ \(b)"
    }

    /// Git deletes its temporary copies once the tool exits; a window restored after that has nothing to show.
    var filesExist: Bool {
        [left, right].compactMap(\.self).allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Tells a waiting `differ --wait` that its window has closed.
    func notifyClosed() {
        guard let waitID else { return }
        DistributedNotificationCenter.default().postNotificationName(
            Self.windowClosed, object: waitID, userInfo: nil, deliverImmediately: true
        )
    }
}
