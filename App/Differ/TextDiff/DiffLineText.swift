import DifferKit
import DifferSyntax
import SwiftUI

/// A line's text, coloured by its syntax, with its changed words highlighted.
struct DiffLineText: View {
    let line: DiffLine
    var spans: [SyntaxSpan] = []
    let wrapLines: Bool

    @Environment(\.syntaxHighlighting) private var syntaxHighlighting

    var body: some View {
        Text(attributed)
            .font(.system(size: 12, design: .monospaced))
            .lineLimit(wrapLines ? nil : 1)
            .fixedSize(horizontal: !wrapLines, vertical: true)
            .frame(maxWidth: wrapLines ? .infinity : nil, alignment: .leading)
    }

    private var attributed: AttributedString {
        DiffLineText.attributed(
            line.text,
            spans: syntaxHighlighting ? spans : [],
            changes: line.inlineChanges,
            changeColor: line.kind == .added ? DiffColors.addedHighlight : DiffColors.removedHighlight
        )
    }

    /// The text with syntax colours and changed-word backgrounds, ranges in `Character` offsets;
    /// tabs become four spaces afterwards, so the offsets still match the original text.
    static func attributed(_ text: String, spans: [SyntaxSpan], changes: [Range<Int>] = [], changeColor: Color = .clear) -> AttributedString {
        guard !text.isEmpty else { return AttributedString(" ") }
        var string = AttributedString(text)
        let indices = Array(string.characters.indices)
        func range(_ offsets: Range<Int>) -> Range<AttributedString.Index>? {
            guard offsets.lowerBound < offsets.upperBound, offsets.upperBound <= indices.count else { return nil }
            let end = offsets.upperBound == indices.count ? string.endIndex : indices[offsets.upperBound]
            return indices[offsets.lowerBound] ..< end
        }
        for span in spans {
            if let range = range(span.range) { string[range].foregroundColor = SyntaxColors.color(for: span.kind) }
        }
        for change in changes {
            if let range = range(change) { string[range].backgroundColor = changeColor }
        }
        guard text.contains("\t") else { return string }
        var expanded = AttributedString()
        for run in string.runs {
            let piece = String(string[run.range].characters).replacingOccurrences(of: "\t", with: "    ")
            expanded.append(AttributedString(piece, attributes: run.attributes))
        }
        return expanded
    }
}
