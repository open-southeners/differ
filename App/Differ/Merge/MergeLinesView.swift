import DifferSyntax
import SwiftUI

/// Lines of text in the diff font, tinted, with an empty-block placeholder.
struct MergeLinesView: View {
    let lines: [String]
    /// Each line's syntax spans; empty for plain text.
    var spans: [[SyntaxSpan]] = []
    var tint: Color? = nil
    var emptyText = String(localized: "No lines")

    @Environment(\.syntaxHighlighting) private var syntaxHighlighting

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if lines.isEmpty {
                Text(emptyText)
                    .italic()
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 2)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(DiffLineText.attributed(display(line), spans: syntaxHighlighting && index < spans.count ? spans[index] : []))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.system(size: 12, design: .monospaced))
        .textSelection(.enabled)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.map { $0.opacity(0.12) } ?? .clear)
    }

    /// Without its line break (a blank line still takes a line's height, as `attributed` gives it a space).
    private func display(_ line: String) -> String {
        MergeSyntax.withoutLineBreak(line)
    }
}
