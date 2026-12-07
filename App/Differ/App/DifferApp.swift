import SwiftUI

@main
struct DifferApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var launchRequests = LaunchRequests(arguments: CommandLine.arguments)

    var body: some Scene {
        // A window can be opened for a request (the quick-compare panel's "Open in Differ"), or empty with ⌘N.
        WindowGroup(for: LaunchRequest.self) { $request in
            RootView(request: request)
                .environment(launchRequests)
        }
        .defaultSize(width: 1200, height: 780)
        // Files and links opened from outside go to the app delegate, which shows them in a panel; without this,
        // SwiftUI would also open an empty window for each one.
        .handlesExternalEvents(matching: [])
        .commands { DifferCommands() }

        Settings {
            SettingsView()
        }
    }
}
