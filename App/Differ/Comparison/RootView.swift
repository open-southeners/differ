import SwiftUI

/// Switches a window between setting up a comparison and showing it.
struct RootView: View {
    /// What this window was opened for, if anything.
    var request: LaunchRequest?

    @State private var session = ComparisonSession()
    @Environment(LaunchRequests.self) private var launchRequests
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if case let .tool(toolRequest) = request, toolRequest.isMerge {
                MergeView(request: toolRequest)
            } else {
                comparison
            }
        }
        .frame(minWidth: 760, minHeight: 480)
        .focusedSceneValue(session)
        .onChange(of: LaunchWindowGate.shared.dropLaunchWindow, initial: true) {
            closeIfUnneededAtLaunch()
        }
        .task {
            if case let .tool(toolRequest) = request, !toolRequest.filesExist {
                dismiss()
                return
            }
            if let request = request ?? launchRequests.take() {
                await request.perform(in: session)
            }
        }
        .onDisappear {
            if case let .tool(toolRequest) = request { toolRequest.notifyClosed() }
        }
    }

    @ViewBuilder
    private var comparison: some View {
        Group {
            switch session.phase {
            case .setup:
                WelcomeView(session: session)
            case .loading:
                ProgressView("Comparing…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .ready(comparison):
                ComparisonView(session: session, comparison: comparison)
            case let .failed(message):
                ContentUnavailableView {
                    Label("Couldn't Compare", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Start Over") { session.startOver() }
                }
            }
        }
    }

    /// Closes this window when it's the empty one SwiftUI opened at a launch meant only for panels.
    private func closeIfUnneededAtLaunch() {
        guard request == nil, case .setup = session.phase else { return }
        if LaunchWindowGate.shared.claimLaunchWindow() { dismiss() }
    }
}
