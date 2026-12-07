/// One side of a repository comparison.
public enum GitRevision: Sendable, Hashable, Codable {
    /// Files on disk now, including untracked ones git doesn't ignore.
    case workingTree
    /// What's staged for the next commit.
    case staged
    /// A branch, tag or commit, as git names it.
    case commit(String)

    /// How the revision travels in a `differ://` link: git's own name, or `:worktree` or `:staged`, which no git
    /// name can be (git doesn't allow colons in ref names). Kept in step with the `differ` tool.
    public var linkValue: String {
        switch self {
        case .workingTree: ":worktree"
        case .staged: ":staged"
        case let .commit(name): name
        }
    }

    public init(linkValue: String) {
        switch linkValue {
        case ":worktree": self = .workingTree
        case ":staged": self = .staged
        default: self = .commit(linkValue)
        }
    }

    public var title: String {
        switch self {
        case .workingTree: String(localized: "Working Tree")
        case .staged: String(localized: "Staged")
        case let .commit(name): name
        }
    }
}
