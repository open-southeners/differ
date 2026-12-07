import DifferKit

/// One rendered row of a text diff.
struct DiffRow: Identifiable, Sendable {
    enum Content: Sendable {
        case hunk(String)
        case line(DiffLine)
        case pair(SideBySideRow)
    }

    let id: Int
    let content: Content
}
