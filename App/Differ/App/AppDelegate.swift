import AppKit

/// Receives `differ://` links and patch files opened from Finder. Requests from the `differ` tool (git, Tower)
/// open in windows; the rest in a quick-compare panel.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let launchDate = Date.now

    func applicationDidFinishLaunching(_ notification: Notification) {
        if UserDefaults.standard.object(forKey: DiffPreferences.finderSpaceCompareKey) as? Bool ?? true {
            FinderSpaceInterceptor.shared.start()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let requests = urls.compactMap(LaunchRequest.init(url:))
        guard !requests.isEmpty else { return }
        for request in requests {
            if case .tool = request {
                WindowOpener.open(request)
            } else {
                QuickComparePanel.show(request)
            }
        }
        // SwiftUI opens an empty window at launch; when the app was launched just to show a panel, it closes itself.
        if Date.now.timeIntervalSince(launchDate) < 3 {
            LaunchWindowGate.shared.appWasLaunchedForFiles()
        }
    }
}
