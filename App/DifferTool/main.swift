import AppKit

// `differ`: opens a comparison in Differ from a shell, git or Tower.
//
//   differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
//   differ [--wait] FILE.patch
//   differ --merge BASE LOCAL REMOTE MERGED
//   differ --git [--repo PATH] [--staged] [REV [REV] | REV..REV]
//
// With --wait it returns once the comparison's window closes, as git difftool needs: git deletes its
// temporary copies as soon as the tool exits. --merge always waits, and exits 0 only when the merge was saved,
// so `git mergetool` (with trustExitCode) knows whether the file was resolved.

let usage = """
Usage: differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
       differ [--wait] FILE.patch
       differ --merge [--left-name NAME] [--right-name NAME] BASE LOCAL REMOTE MERGED
       differ --git [--wait] [--repo PATH] [--staged] [REV [REV] | REV..REV]

Compares two files or folders in Differ, opens a patch, resolves a merge
conflict (exits 0 when the merge is saved, 1 when it's cancelled), or compares
two revisions of a git repository.

With --git, REV is any branch, tag or commit. With no REV it compares HEAD
with the working tree; with one, that revision with the working tree; with
two (or A..B), one revision with the other. The repository is the one
holding the current folder unless --repo names another.

  -w, --wait          Return only when the comparison's window is closed.
  --left-name NAME    Name shown for the left side instead of its file name.
  --right-name NAME   Name shown for the right side.
  --git               Compare revisions of a git repository.
  --repo PATH         The repository to compare (implies --git).
  --staged            With --git, compare against the staged files instead
                      of the working tree.
  -h, --help          Show this help.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("differ: \(message)\n".utf8))
    exit(2)
}

var wait = false
var merge = false
var gitMode = false
var staged = false
var repoPath: String?
var leftName: String?
var rightName: String?
var paths: [String] = []

var arguments = CommandLine.arguments.dropFirst().makeIterator()
while let argument = arguments.next() {
    switch argument {
    case "-w", "--wait": wait = true
    case "--merge": merge = true; wait = true
    case "--git": gitMode = true
    case "--staged", "--cached": staged = true
    case "--repo":
        guard let value = arguments.next() else { fail("--repo needs a path") }
        repoPath = value
        gitMode = true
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
if gitMode || staged {
    guard !merge else { fail("--git and --merge can't be combined") }
    guard leftName == nil, rightName == nil else { fail("--left-name and --right-name don't apply to --git") }
    gitMode = true
} else if merge {
    guard paths.count == 4 else { fail("--merge needs BASE LOCAL REMOTE MERGED\n\n\(usage)") }
} else {
    guard (1 ... 2).contains(paths.count) else { fail("expected two paths to compare, or one patch file\n\n\(usage)") }
}

let cwd = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory)
let urls = gitMode ? [] : paths.map { URL(filePath: $0, relativeTo: cwd).standardizedFileURL }
// A merge's base is missing when both sides added the file.
for (index, url) in urls.enumerated() where !(merge && index == 0) && !FileManager.default.fileExists(atPath: url.path) {
    fail("no such file or folder: \(url.path)")
}

/// Runs git in the current folder (or `folder`); nil if it fails.
func git(_ arguments: String..., in folder: URL? = nil) -> String? {
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/git")
    process.arguments = (folder.map { ["-C", $0.path] } ?? []) + arguments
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

/// Spellings for the working tree and staged files in a `differ://` link, as the app's `GitRevision` reads them.
let workingTreeLink = ":worktree"
let stagedLink = ":staged"

/// For --git: the repository's top folder and the two revisions, checked here so mistakes show in the shell.
var repository: (root: String, old: String, new: String)?
if gitMode {
    let folder = URL(filePath: repoPath ?? ".", directoryHint: .isDirectory, relativeTo: cwd).standardizedFileURL
    guard FileManager.default.fileExists(atPath: folder.path) else { fail("no such folder: \(folder.path)") }
    guard let root = git("rev-parse", "--show-toplevel", in: folder) else { fail("not a git repository: \(folder.path)") }
    var revisions = paths
    // `A..B` as git diff takes it; an empty side means HEAD. (`A...B`, from the merge base, isn't supported.)
    if revisions.count == 1, let range = revisions[0].range(of: "..") {
        let a = String(revisions[0][..<range.lowerBound])
        let b = String(revisions[0][range.upperBound...])
        guard !b.hasPrefix(".") else { fail("A...B isn't supported; give the two revisions") }
        revisions = [a.isEmpty ? "HEAD" : a, b.isEmpty ? "HEAD" : b]
    }
    guard revisions.count <= 2 else { fail("--git takes at most two revisions\n\n\(usage)") }
    guard !(staged && revisions.count == 2) else { fail("--staged compares one revision with the staged files") }
    for revision in revisions where git("rev-parse", "--verify", "--quiet", "--end-of-options", "\(revision)^{commit}", in: folder) == nil {
        fail("unknown revision: \(revision)")
    }
    let other = staged ? stagedLink : workingTreeLink
    switch revisions.count {
    case 0: repository = (root, "HEAD", other)
    case 1: repository = (root, revisions[0], other)
    default: repository = (root, revisions[0], revisions[1])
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
var items: [URLQueryItem] = []
if let repository {
    items += [
        URLQueryItem(name: "repo", value: repository.root),
        URLQueryItem(name: "old", value: repository.old),
        URLQueryItem(name: "new", value: repository.new),
    ]
} else {
    items.append(URLQueryItem(name: "left", value: sides[0].path))
    if sides.count > 1 { items.append(URLQueryItem(name: "right", value: sides[1].path)) }
}
if merge {
    items.append(URLQueryItem(name: "base", value: urls[0].path))
    items.append(URLQueryItem(name: "merged", value: urls[3].path))
    items.append(URLQueryItem(name: "mergedName", value: paths[3]))
}
if let leftName { items.append(URLQueryItem(name: "leftName", value: leftName)) }
if let rightName { items.append(URLQueryItem(name: "rightName", value: rightName)) }
if let waitID { items.append(URLQueryItem(name: "wait", value: waitID)) }
if merge || repository != nil {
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
    ) { _ in
        // A closure that only calls `finish()` would return `Never`, not the `Void` the
        // observer wants, and Xcode 26's compiler can't settle `assumeIsolated`'s type.
        MainActor.assumeIsolated { () -> Void in finish() }
    }
}

let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = true
NSWorkspace.shared.open([link], withApplicationAt: app, configuration: configuration) { running, error in
    if let error { fail(error.localizedDescription) }
    guard waitID != nil else { exit(0) }
    // Stop waiting if Differ quits with the window still open.
    DispatchQueue.main.async {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if running?.isTerminated ?? true { MainActor.assumeIsolated { () -> Void in finish() } }
        }
    }
}
RunLoop.main.run()
