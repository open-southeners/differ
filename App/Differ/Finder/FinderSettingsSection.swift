import ServiceManagement
import SwiftUI

/// Settings for comparing two files with Space in Finder, with the permissions it needs.
struct FinderSettingsSection: View {
    @AppStorage(DiffPreferences.finderSpaceCompareKey) private var spaceCompare = true
    @State private var accessibility = false
    @State private var automation = FinderPermissions.AutomationState.notAsked
    @State private var running = false
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Section {
            Toggle(isOn: $spaceCompare) {
                Text("Space compares two selected files")
                Text("Select two files or folders in Finder and press Space to compare them in Differ. Any other selection opens Quick Look as usual.")
            }
            if spaceCompare {
                LabeledContent("Accessibility") {
                    if accessibility {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Allow…") {
                            FinderPermissions.requestAccessibility()
                            FinderPermissions.openPrivacySettings("Privacy_Accessibility")
                        }
                    }
                }
                .help("Lets Differ notice Space in Finder and keep Quick Look from opening for that key press")
                LabeledContent("Finder automation") {
                    switch automation {
                    case .granted:
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .denied:
                        Button("Open Settings…") { FinderPermissions.openPrivacySettings("Privacy_Automation") }
                    case .notAsked, .finderNotRunning:
                        Button("Allow…") {
                            Task.detached { _ = FinderPermissions.automationState(ask: true) }
                        }
                    }
                }
                .help("Lets Differ read which files are selected in Finder")
                if accessibility, automation == .granted, !running {
                    Text("Restart Differ to start using Space in Finder.")
                        .foregroundStyle(.orange)
                }
            }
            Toggle(isOn: $openAtLogin) {
                Text("Open Differ at login")
                Text("Space in Finder only works while Differ is running.")
            }
            .onChange(of: openAtLogin) { _, enabled in
                do {
                    if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                } catch {
                    openAtLogin = SMAppService.mainApp.status == .enabled
                }
            }
        } header: {
            Text("Space to Compare")
        }
        .onChange(of: spaceCompare) { _, enabled in
            if enabled {
                if !FinderSpaceInterceptor.shared.start() { FinderPermissions.requestAccessibility() }
            } else {
                FinderSpaceInterceptor.shared.stop()
            }
        }
        // Permissions are granted in System Settings, so check again while this is open.
        .task {
            while !Task.isCancelled {
                accessibility = FinderPermissions.accessibilityGranted
                automation = await Task.detached { FinderPermissions.automationState(ask: false) }.value
                if spaceCompare, accessibility { FinderSpaceInterceptor.shared.start() }
                running = FinderSpaceInterceptor.shared.isRunning
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
