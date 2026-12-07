import AppKit

// `differ`: opens a comparison in Differ from a shell, git or Tower.
//
//   differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
//   differ [--wait] FILE.patch
//   differ --merge BASE LOCAL REMOTE MERGED
//
// With --wait it returns once the comparison's window closes, as git difftool needs: git deletes its
// temporary copies as soon as the tool exits. --merge always waits, and exits 0 only when the merge was saved,
// so `git mergetool` (with trustExitCode) knows whether the file was resolved.

let usage = """
Usage: differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
       differ [--wait] FILE.patch
       differ --merge [--left-name NAME] [--right-name NAME] BASE LOCAL REMOTE MERGED

Compares two files or folders in Differ, opens a patch, or resolves a merge
conflict (exits 0 when the merge is saved, 1 when it's cancelled).

  -w, --wait          Return only when the comparison's window is closed.
  --left-name NAME    Name shown for the left side instead of its file name.
  --right-name NAME   Name shown for the right side.
  -h, --help          Show this help.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("differ: \(message)\n".utf8))
    exit(2)
}

var wait = false
var merge = false
var leftName: String?
var rightName: String?
var paths: [String] = []

var arguments = CommandLine.arguments.dropFirst().makeIterator()
while let argument = arguments.next() {
    switch argument {
    case "-w", "--wait": wait = true
    case "--merge": merge = true; wait = true
    case "--left-name":
        guard let value = arguments.next() else { fail("--left-name needs a value") }
        leftName = value
    case "--right-name":
        guard let value = arguments.next() else { fail("--right-name needs a value") }
        rightName = value
    case "-h", "--help": print(usage); exit(0)
    case "--": while let path = arguments.next() { paths.append(path) }
    default:
        if argument.hasPrefix("-"), argument.count > 1 { fail("unknown option \(argument)\n\n\(usage)") }
        paths.append(argument)
    }
}
if merge {
    guard paths.count == 4 else { fail("--merge needs BASE LOCAL REMOTE MERGED\n\n\(usage)") }
} else {
    guard (1 ... 2).contains(paths.count) else { fail("expected two paths to compare, or one patch file\n\n\(usage)") }
}

let cwd = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory)
let urls = paths.map { URL(filePath: $0, relativeTo: cwd).standardizedFileURL }
// A merge's base is missing when both sides added the file.
for (index, url) in urls.enumerated() where !(merge && index == 0) && !FileManager.default.fileExists(atPath: url.path) {
    fail("no such file or folder: \(url.path)")
}

/// Runs git in the current folder; nil if it fails.
func git(_ arguments: String...) -> String? {
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/git")
    process.arguments = arguments
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return nil }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    return process.terminationStatus == 0 && !text.isEmpty ? text : nil
}

// Name the sides after what's being merged: the current branch, and the branch or commit coming in.
if merge {
    if leftName == nil {
        leftName = git("symbolic-ref", "--short", "-q", "HEAD") ?? git("rev-parse", "--short", "HEAD")
    }
    if rightName == nil {
        for head in ["MERGE_HEAD", "REBASE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD"] {
            if let name = git("name-rev", "--name-only", "--no-undefined", head) {
                rightName = name.replacingOccurrences(of: "remotes/", with: "")
                break
            }
        }
    }
}

/// The Differ.app this tool ships in (Contents/Helpers/differ), even when reached through a symlink.
func differApp() -> URL? {
    if let executable = Bundle.main.executableURL?.resolvingSymlinksInPath() {
        let app = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if app.pathExtension == "app" { return app }
    }
    return NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.unikia.differ")
}
guard let app = differApp() else { fail("Differ.app couldn't be found") }

/// The secret the app checks before writing a merge, shared through a file only this user can read.
/// Kept in step with `ToolToken` in the app.
func toolToken() -> String? {
    let url = URL.applicationSupportDirectory.appending(path: "com.unikia.differ/tool-token")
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

let waitID = wait ? UUID().uuidString : nil
var components = URLComponents()
components.scheme = "differ"
components.host = "open"
let sides = merge ? Array(urls[1 ... 2]) : urls
var items: [URLQueryItem] = [URLQueryItem(name: "left", value: sides[0].path)]
if sides.count > 1 { items.append(URLQueryItem(name: "right", value: sides[1].path)) }
if merge {
    items.append(URLQueryItem(name: "base", value: urls[0].path))
    items.append(URLQueryItem(name: "merged", value: urls[3].path))
    items.append(URLQueryItem(name: "mergedName", value: paths[3]))
}
if let leftName { items.append(URLQueryItem(name: "leftName", value: leftName)) }
if let rightName { items.append(URLQueryItem(name: "rightName", value: rightName)) }
if let waitID { items.append(URLQueryItem(name: "wait", value: waitID)) }
if merge {
    guard let token = toolToken() else { fail("couldn't read or create Differ's tool token") }
    items.append(URLQueryItem(name: "token", value: token))
}
components.queryItems = items
guard let link = components.url else { fail("couldn't build the request") }

/// Whether a merge was saved; a cancelled one exits 1 so git keeps the file conflicted.
var mergeSaved = false
@MainActor func finish() -> Never { exit(merge && !mergeSaved ? 1 : 0) }

if let waitID {
    DistributedNotificationCenter.default().addObserver(
        forName: Notification.Name("com.unikia.differ.mergeSaved"), object: waitID, queue: .main
    ) { _ in MainActor.assumeIsolated { mergeSaved = true } }
    DistributedNotificationCenter.default().addObserver(
        forName: Notification.Name("com.unikia.differ.windowClosed"), object: waitID, queue: .main
    ) { _ in MainActor.assumeIsolated { finish() } }
}

let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = true
NSWorkspace.shared.open([link], withApplicationAt: app, configuration: configuration) { running, error in
    if let error { fail(error.localizedDescription) }
    guard waitID != nil else { exit(0) }
    // Stop waiting if Differ quits with the window still open.
    DispatchQueue.main.async {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if running?.isTerminated ?? true { MainActor.assumeIsolated { finish() } }
        }
    }
}
RunLoop.main.run()
