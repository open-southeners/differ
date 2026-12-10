import DifferKit

/// Syntax highlighting for a three-way merge's blocks. Each side is parsed whole, so a block is
/// coloured in the context of the file around it.
public struct MergeSyntax: Sendable {
    public enum Side: Sendable, Hashable {
        case base, ours, theirs
    }

    /// Spans by line index in each side's whole text.
    private var spans: [Side: [Int: [SyntaxSpan]]] = [:]
    /// Where each chunk's block starts in each side's text.
    private var starts: [MergeChunk.ID: [Side: Int]] = [:]

    public static let none = MergeSyntax()

    private init() {}

    public init(chunks: [MergeChunk], language: SyntaxLanguage?) {
        guard let language else { return }
        var sides: [Side: [String]] = [.base: [], .ours: [], .theirs: []]
        for chunk in chunks {
            var chunkStarts: [Side: Int] = [:]
            for side in [Side.base, .ours, .theirs] {
                chunkStarts[side] = sides[side]!.count
                sides[side]!.append(contentsOf: Self.block(chunk, side).map(Self.withoutLineBreak))
            }
            starts[chunk.id] = chunkStarts
        }
        for (side, lines) in sides where !lines.isEmpty {
            spans[side] = SyntaxHighlighter.highlight(lines: lines, language: language)
        }
    }

    /// One block's spans, a list per line of `chunk`'s lines on `side`.
    public func spans(_ chunk: MergeChunk, _ side: Side) -> [[SyntaxSpan]] {
        guard let start = starts[chunk.id]?[side], let sideSpans = spans[side] else { return [] }
        return Self.block(chunk, side).indices.map { sideSpans[start + $0] ?? [] }
    }

    private static func block(_ chunk: MergeChunk, _ side: Side) -> [String] {
        switch side {
        case .base: chunk.base
        case .ours: chunk.ours
        case .theirs: chunk.theirs
        }
    }

    /// Merge lines keep their line endings; highlighting works on the text without them.
    public static func withoutLineBreak(_ line: String) -> String {
        if line.hasSuffix("\r\n") { return String(line.dropLast(2)) }
        if line.hasSuffix("\n") { return String(line.dropLast()) }
        return line
    }
}
