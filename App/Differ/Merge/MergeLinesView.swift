import SwiftUI

/// Lines of text in the diff font, tinted, with an empty-block placeholder.
struct MergeLinesView: View {
    let lines: [String]
    var tint: Color? = nil
    var emptyText = String(localized: "No lines")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if lines.isEmpty {
                Text(emptyText)
                    .italic()
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 2)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: display(line))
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

    /// Without its line break; a blank line still takes a line's height.
    private func display(_ line: String) -> String {
        let trimmed = line.hasSuffix("\r\n") ? String(line.dropLast(2)) : line.hasSuffix("\n") ? String(line.dropLast()) : line
        return trimmed.isEmpty ? " " : trimmed
    }
}
