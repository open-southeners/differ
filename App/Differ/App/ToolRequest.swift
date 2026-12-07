import DifferKit
import Foundation

/// A comparison asked for by the `differ` command-line tool, as git and Tower run it. It opens in a window,
/// can name each side (git hands over temporary copies), and can be waited on until its window closes.
struct ToolRequest: Codable, Hashable, Sendable {
    var left: URL
    /// Nil to open `left` as a patch.
    var right: URL?
    var leftName: String?
    var rightName: String?
    /// For a merge (`git mergetool`): the common ancestor (may be missing), and the file to write the result to,
    /// with `left` as ours and `right` as theirs.
    var base: URL?
    var merged: URL?
    /// The merged file as git named it, relative to the repository.
    var mergedName: String?
    /// For a repository comparison (`differ --git`): the revisions to compare, with `left` as the repository.
    var oldRevision: GitRevision?
    var newRevision: GitRevision?
    /// Posted back with `ToolRequest.windowClosed` when the window closes, so a waiting tool can exit.
    var waitID: String?

    /// Distributed notification posted when a waited-on window closes; its object is the `waitID`.
    static let windowClosed = Notification.Name("com.unikia.differ.windowClosed")
    /// Posted before `windowClosed` when a merge was saved, so the tool reports it resolved.
    static let mergeSaved = Notification.Name("com.unikia.differ.mergeSaved")

    var isMerge: Bool { merged != nil }

    /// The revisions of a repository comparison.
    var revisions: (old: GitRevision, new: GitRevision)? {
        guard let oldRevision, let newRevision else { return nil }
        return (oldRevision, newRevision)
    }

    /// `differ://open?left=/a&right=/b&leftName=…&rightName=…&wait=…`, or
    /// `differ://open?repo=/r&old=main&new=:worktree&token=…` for two revisions of a repository.
    init?(url: URL) {
        guard url.scheme == "differ", url.host() == "open",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }
        // Reading a repository runs git in it, so like a merge only the `differ` tool can ask for one.
        if let repo = value("repo") {
            guard ToolToken.isValid(value("token")), let old = value("old"), let new = value("new") else { return nil }
            left = URL(filePath: repo, directoryHint: .isDirectory)
            oldRevision = GitRevision(linkValue: old)
            newRevision = GitRevision(linkValue: new)
            waitID = value("wait")
            return
        }
        guard let left = value("left") else { return nil }
        self.left = URL(filePath: left)
        right = value("right").map { URL(filePath: $0) }
        leftName = value("leftName")
        rightName = value("rightName")
        waitID = value("wait")
        // A merge writes to a file, so only the `differ` tool, which knows the shared secret, can ask for one.
        if value("merged") != nil {
            guard ToolToken.isValid(value("token")) else { return nil }
            base = value("base").map { URL(filePath: $0) }
            merged = value("merged").map { URL(filePath: $0) }
            mergedName = value("mergedName")
        }
    }

    var title: String {
        if isMerge { return String(localized: "Merge \(mergedName ?? merged?.lastPathComponent ?? "")") }
        if let revisions { return "\(left.lastPathComponent): \(revisions.old.title) ↔ \(revisions.new.title)" }
        guard let right else { return leftName ?? left.lastPathComponent }
        let a = leftName ?? left.lastPathComponent
        let b = rightName ?? right.lastPathComponent
        return a == b ? a : "\(a) ↔ \(b)"
    }

    /// Git deletes its temporary copies once the tool exits; a window restored after that has nothing to show.
    var filesExist: Bool {
        [left, right, merged].compactMap(\.self).allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Tells a waiting `differ --merge` that the merge was saved.
    func notifyMergeSaved() {
        guard let waitID else { return }
        DistributedNotificationCenter.default().postNotificationName(
            Self.mergeSaved, object: waitID, userInfo: nil, deliverImmediately: true
        )
    }

    /// Tells a waiting `differ --wait` that its window has closed.
    func notifyClosed() {
        guard let waitID else { return }
        DistributedNotificationCenter.default().postNotificationName(
            Self.windowClosed, object: waitID, userInfo: nil, deliverImmediately: true
        )
    }
}
