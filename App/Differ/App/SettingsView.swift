import SwiftUI

/// App settings, one tab per area; the window fits each tab's height.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("Comparison", systemImage: "rectangle.split.2x1") {
                settingsPage { ComparisonSettingsTab() }
            }
            Tab("Finder", systemImage: "folder") {
                settingsPage { Form { FinderSettingsSection() } }
            }
            Tab("Git", systemImage: "arrow.triangle.branch") {
                settingsPage { Form { GitSettingsSection() } }
            }
        }
    }

    private func settingsPage(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .formStyle(.grouped)
            .frame(width: 480)
            .fixedSize(horizontal: false, vertical: true)
    }
}
