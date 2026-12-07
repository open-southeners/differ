import AppKit

// `differ`: opens a comparison in Differ from a shell, git or Tower.
//
//   differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
//   differ [--wait] FILE.patch
//
// With --wait it returns once the comparison's window closes, as git difftool needs: git deletes its
// temporary copies as soon as the tool exits.

let usage = """
Usage: differ [--wait] [--left-name NAME] [--right-name NAME] LEFT RIGHT
       differ [--wait] FILE.patch

Compares two files or folders in Differ, or opens a patch.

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
var leftName: String?
var rightName: String?
var paths: [String] = []

var arguments = CommandLine.arguments.dropFirst().makeIterator()
while let argument = arguments.next() {
    switch argument {
    case "-w", "--wait": wait = true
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
guard (1 ... 2).contains(paths.count) else { fail("expected two paths to compare, or one patch file\n\n\(usage)") }

let cwd = URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory)
let urls = paths.map { URL(filePath: $0, relativeTo: cwd).standardizedFileURL }
for url in urls where !FileManager.default.fileExists(atPath: url.path) {
    fail("no such file or folder: \(url.path)")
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

let waitID = wait ? UUID().uuidString : nil
var components = URLComponents()
components.scheme = "differ"
components.host = "open"
components.queryItems = [
    URLQueryItem(name: "left", value: urls[0].path),
    urls.count > 1 ? URLQueryItem(name: "right", value: urls[1].path) : nil,
    leftName.map { URLQueryItem(name: "leftName", value: $0) },
    rightName.map { URLQueryItem(name: "rightName", value: $0) },
    waitID.map { URLQueryItem(name: "wait", value: $0) },
].compactMap(\.self)
guard let link = components.url else { fail("couldn't build the request") }

if let waitID {
    DistributedNotificationCenter.default().addObserver(
        forName: Notification.Name("com.unikia.differ.windowClosed"), object: waitID, queue: .main
    ) { _ in exit(0) }
}

let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = true
NSWorkspace.shared.open([link], withApplicationAt: app, configuration: configuration) { running, error in
    if let error { fail(error.localizedDescription) }
    guard waitID != nil else { exit(0) }
    // Stop waiting if Differ quits with the window still open.
    DispatchQueue.main.async {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if running?.isTerminated ?? true { exit(0) }
        }
    }
}
RunLoop.main.run()
