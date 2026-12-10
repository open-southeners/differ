import DifferSyntax
import SwiftUI

/// Lines no side changed, folded down to their ends when long.
struct MergeUnchangedView: View {
    let lines: [String]
    let spans: [[SyntaxSpan]]

    @State private var expanded = false
    private let shownAtEachEnd = 3

    var body: some View {
        if expanded || lines.count <= shownAtEachEnd * 2 + 2 {
            MergeLinesView(lines: lines, spans: spans)
        } else {
            VStack(spacing: 0) {
                MergeLinesView(lines: Array(lines.prefix(shownAtEachEnd)), spans: Array(spans.prefix(shownAtEachEnd)))
                Button {
                    expanded = true
                } label: {
                    Label(String(localized: "\(lines.count - shownAtEachEnd * 2) unchanged lines"), systemImage: "chevron.up.chevron.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .padding(.vertical, 4)
                .background(DiffColors.hunkBackground)
                MergeLinesView(lines: Array(lines.suffix(shownAtEachEnd)), spans: spans.count == lines.count ? Array(spans.suffix(shownAtEachEnd)) : [])
            }
        }
    }
}
