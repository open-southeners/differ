/// One stretch of a three-way merge. Lines keep their line endings, so joining them rebuilds the text exactly.
public struct MergeChunk: Sendable, Hashable, Identifiable {
    public enum Kind: Sendable, Hashable {
        /// The same on all three sides.
        case unchanged
        /// Changed only on our side; merged automatically.
        case ours
        /// Changed only on their side; merged automatically.
        case theirs
        /// Changed the same way on both sides.
        case both
        /// Changed differently on each side.
        case conflict
    }

    public var id: Int
    public var kind: Kind
    public var base: [String]
    public var ours: [String]
    public var theirs: [String]

    public init(id: Int, kind: Kind, base: [String], ours: [String], theirs: [String]) {
        self.id = id
        self.kind = kind
        self.base = base
        self.ours = ours
        self.theirs = theirs
    }

    /// What the merge takes without anyone choosing: nil for a conflict.
    public var automaticResult: [String]? {
        switch kind {
        case .unchanged: base
        case .ours, .both: ours
        case .theirs: theirs
        case .conflict: nil
        }
    }
}
