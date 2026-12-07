import Foundation
import Observation

/// Lets the empty window SwiftUI opens at launch close itself when the app was launched only to show
/// files or links (which open in panels), whichever of the two happens first.
@MainActor
@Observable
final class LaunchWindowGate {
    static let shared = LaunchWindowGate()

    /// True while an empty launch window should close.
    private(set) var dropLaunchWindow = false
    @ObservationIgnored private var deadline: Date?

    func appWasLaunchedForFiles() {
        dropLaunchWindow = true
        deadline = .now + 5
    }

    /// True once, for the first empty window that asks shortly after launch.
    func claimLaunchWindow() -> Bool {
        guard dropLaunchWindow else { return false }
        dropLaunchWindow = false
        return deadline.map { Date.now < $0 } ?? false
    }
}
