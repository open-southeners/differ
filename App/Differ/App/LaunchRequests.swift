import Observation

/// Hands the command-line request to the first window that asks for it.
@MainActor
@Observable
final class LaunchRequests {
    private var pending: LaunchRequest?

    init(arguments: [String]) {
        pending = LaunchRequest(arguments: arguments)
    }

    func take() -> LaunchRequest? {
        defer { pending = nil }
        return pending
    }
}
