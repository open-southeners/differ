import Foundation

/// A branch, tag or commit to pick from.
public struct GitRef: Sendable, Hashable, Identifiable {
    public enum Kind: Sendable, Hashable {
        case branch
        case remoteBranch
        case tag
        case commit
    }

    public var kind: Kind
    /// What git calls it: `main`, `origin/main`, `v1.2`, or a short commit hash.
    public var name: String
    public var shortHash: String
    public var subject: String
    public var date: String

    public var id: String { "\(kind)/\(name)" }
}
