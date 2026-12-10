import DifferKit
import DifferSyntax

/// One rendered row of a text diff, with its code's syntax highlighting.
struct DiffRow: Identifiable, Sendable {
    enum Content: Sendable {
        case hunk(String)
        case line(DiffLine, [SyntaxSpan])
        case pair(SideBySideRow, left: [SyntaxSpan], right: [SyntaxSpan])
    }

    let id: Int
    let content: Content
}
