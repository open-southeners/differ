import Foundation

/// A secret shared by the app and its `differ` tool through a file only this user can read. Merge requests
/// carry it, so a `differ://` link from a web page or another app can't make Differ write over a file.
enum ToolToken {
    /// Kept in step with the copy in the `differ` tool.
    static var url: URL {
        URL.applicationSupportDirectory.appending(path: "com.unikia.differ/tool-token")
    }

    /// The secret, created on first use.
    static func current() -> String? {
        if let token = try? String(contentsOf: url, encoding: .utf8), token.count >= 32 { return token }
        let token = UUID().uuidString + UUID().uuidString
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(token.utf8).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return token
        } catch {
            return nil
        }
    }

    static func isValid(_ candidate: String?) -> Bool {
        guard let candidate, let token = current() else { return false }
        return candidate == token
    }
}
