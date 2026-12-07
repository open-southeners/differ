import SwiftUI

/// Menu commands that act on the focused window's comparison.
struct DifferCommands: Commands {
    @FocusedValue(ComparisonSession.self) private var session

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open Patch…") { openPatch() }
                .keyboardShortcut("o")
                .disabled(session == nil)
            Button("Paste Patch") { pastePatch() }
                .keyboardShortcut("v", modifiers: [.command, .shift])
                .disabled(session == nil)
        }
        CommandMenu("Compare") {
            Button("Swap Sides") {
                Task { await session?.swapSides() }
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            .disabled(session?.canSwap != true)
            Button("New Comparison") { session?.startOver() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(session?.comparison == nil)
        }
    }

    private func openPatch() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.diff, .plainText, .item]
        guard panel.runModal() == .OK, let url = panel.url, let session else { return }
        Task { await session.openPatch(url) }
    }

    private func pastePatch() {
        guard let text = NSPasteboard.general.string(forType: .string), let session else { return }
        Task { await session.openPatch(text: text) }
    }
}
