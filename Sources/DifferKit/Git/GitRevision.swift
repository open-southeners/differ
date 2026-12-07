/// One side of a repository comparison.
public enum GitRevision: Sendable, Hashable, Codable {
    /// Files on disk now, including untracked ones git doesn't ignore.
    case workingTree
    /// What's staged for the next commit.
    case staged
    /// A branch, tag or commit, as git names it.
    case commit(String)

    public var title: String {
        switch self {
        case .workingTree: String(localized: "Working Tree")
        case .staged: String(localized: "Staged")
        case let .commit(name): name
        }
    }
}
