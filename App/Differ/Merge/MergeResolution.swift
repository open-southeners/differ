/// How a conflict is resolved.
enum MergeResolution: Hashable {
    case ours
    case theirs
    case oursThenTheirs
    case theirsThenOurs
    case base
    /// Text typed in by hand.
    case custom(String)

    func title(ours: String, theirs: String) -> String {
        switch self {
        case .ours: String(localized: "Using \(ours)")
        case .theirs: String(localized: "Using \(theirs)")
        case .oursThenTheirs: String(localized: "\(ours), then \(theirs)")
        case .theirsThenOurs: String(localized: "\(theirs), then \(ours)")
        case .base: String(localized: "Using the original")
        case .custom: String(localized: "Edited by hand")
        }
    }
}
