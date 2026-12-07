import AppKit

/// Sets Differ up as the diff tool for the shell, `git difftool` and Tower, all through the `differ`
/// command-line tool inside the app.
enum GitIntegration {
    /// `Differ.app/Contents/Helpers/differ`.
    static var toolURL: URL {
        Bundle.main.bundleURL.appending(path: "Contents/Helpers/differ")
    }

    // MARK: Command-line tool

    /// Folders on the default PATH where `differ` can be linked, most likely to be writable first.
    static let linkFolders = ["/opt/homebrew/bin", "/usr/local/bin"]

    /// Where `differ` is linked to this app's tool, if anywhere.
    static var installedLink: URL? {
        linkFolders.map { URL(filePath: $0).appending(path: "differ") }.first { link in
            (try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) == toolURL.path
        }
    }

    /// The first link folder this user can write to.
    static var writableLinkFolder: URL? {
        linkFolders.map { URL(filePath: $0) }.first { FileManager.default.isWritableFile(atPath: $0.path) }
    }

    /// Links `differ` into a folder on the PATH, replacing an older link of Differ's.
    static func installLink() throws -> URL {
        guard let folder = writableLinkFolder else { throw CocoaError(.fileWriteNoPermission) }
        let link = folder.appending(path: "differ")
        if (try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != nil {
            try FileManager.default.removeItem(at: link)
        }
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: toolURL)
        return link
    }

    /// What to run in Terminal when no link folder is writable.
    static var installCommand: String {
        "sudo mkdir -p /usr/local/bin && sudo ln -sf '\(toolURL.path)' /usr/local/bin/differ"
    }

    // MARK: git difftool

    /// `difftool.differ.cmd`: waits for the window, and names single files by their path in the repository
    /// (git hands over temporary copies). `$MERGED` is empty for `--dir-diff`, which keeps the folder names.
    static var difftoolCommand: String {
        "\"\(toolURL.path)\" --wait --left-name \"$MERGED\" --right-name \"$MERGED\" \"$LOCAL\" \"$REMOTE\""
    }

    static var isDifftoolConfigured: Bool {
        (try? git("config", "--global", "--get", "diff.tool")) == "differ"
            && (try? git("config", "--global", "--get", "difftool.differ.cmd")) == difftoolCommand
    }

    /// Makes Differ git's default difftool, in the user's global git config.
    static func configureDifftool() throws {
        try git("config", "--global", "diff.tool", "differ")
        try git("config", "--global", "difftool.differ.cmd", difftoolCommand)
        try git("config", "--global", "difftool.prompt", "false")
    }

    // MARK: git mergetool

    /// `mergetool.differ.cmd`: Differ exits 0 only once the merge is saved, so git can trust its exit code.
    static var mergetoolCommand: String {
        "\"\(toolURL.path)\" --merge \"$BASE\" \"$LOCAL\" \"$REMOTE\" \"$MERGED\""
    }

    static var isMergetoolConfigured: Bool {
        (try? git("config", "--global", "--get", "merge.tool")) == "differ"
            && (try? git("config", "--global", "--get", "mergetool.differ.cmd")) == mergetoolCommand
    }

    /// Makes Differ git's default mergetool, in the user's global git config.
    static func configureMergetool() throws {
        try git("config", "--global", "merge.tool", "differ")
        try git("config", "--global", "mergetool.differ.cmd", mergetoolCommand)
        try git("config", "--global", "mergetool.differ.trustExitCode", "true")
        try git("config", "--global", "mergetool.prompt", "false")
    }

    @discardableResult
    static func git(_ arguments: String...) throws -> String {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard process.terminationStatus == 0 else {
            throw CocoaError(.executableLoad, userInfo: [NSLocalizedDescriptionKey: "git \(arguments.joined(separator: " ")) failed."])
        }
        return text
    }

    // MARK: Tower

    static let towerIdentifier = "com.fournova.Tower3"

    static var isTowerInstalled: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: towerIdentifier) != nil
    }

    /// Tower reads custom tools from `CompareTools.plist` here, with each tool's launch script beside it.
    static var towerToolsFolder: URL {
        URL.applicationSupportDirectory.appending(path: "\(towerIdentifier)/CompareTools")
    }

    static var towerScript: URL { towerToolsFolder.appending(path: "differ.sh") }
    static var towerList: URL { towerToolsFolder.appending(path: "CompareTools.plist") }

    static var towerScriptContents: String {
        """
        #!/bin/sh
        # Opens Tower's comparisons in Differ. Installed by Differ (Settings › Git).
        DIFFER='\(toolURL.path)'
        if [ ! -x "$DIFFER" ]; then
          APP=$(mdfind 'kMDItemCFBundleIdentifier == "com.unikia.differ"' | head -n 1)
          DIFFER="$APP/Contents/Helpers/differ"
        fi
        if [ ! -x "$DIFFER" ]; then
          echo "Differ couldn't be found." >&2
          exit 128
        fi
        # Merge: LOCAL REMOTE BASE MERGED. Exits 0 only once the merge is saved in Differ.
        if [ -n "$4" ]; then
          exec "$DIFFER" --merge "$3" "$1" "$2" "$4"
        fi
        if [ -n "$3" ]; then
          exec "$DIFFER" --wait --left-name "$3" --right-name "$3" "$1" "$2"
        fi
        exec "$DIFFER" --wait "$1" "$2"

        """
    }

    /// Differ's entry in Tower's list. No changeset support, so Tower offers "Perform Directory Diff" for
    /// commits and branches, which shows them in Differ's folder comparison.
    static var towerEntry: [String: Any] { [
        "Identifier": "differ",
        "DisplayName": "Differ",
        "ApplicationName": "Differ",
        "ApplicationIdentifier": "com.unikia.differ",
        "LaunchScript": "differ.sh",
        "SupportsMergeTool": true,
        "SupportsDiffChangeset": false,
    ] }

    static var isTowerConfigured: Bool {
        guard let script = try? String(contentsOf: towerScript, encoding: .utf8), script == towerScriptContents else { return false }
        return towerEntries().contains { $0["Identifier"] as? String == "differ" }
    }

    /// Adds Differ to Tower's custom tools, keeping any other tools already listed there.
    static func configureTower() throws {
        try FileManager.default.createDirectory(at: towerToolsFolder, withIntermediateDirectories: true)
        try Data(towerScriptContents.utf8).write(to: towerScript, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: towerScript.path)
        let entries = towerEntries().filter { $0["Identifier"] as? String != "differ" } + [towerEntry]
        let data = try PropertyListSerialization.data(fromPropertyList: entries, format: .xml, options: 0)
        try data.write(to: towerList, options: .atomic)
    }

    private static func towerEntries() -> [[String: Any]] {
        guard let data = try? Data(contentsOf: towerList),
              let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] else { return [] }
        return list
    }
}
