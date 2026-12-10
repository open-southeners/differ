import DifferKit
import DifferSyntax
import SwiftUI

/// A change made on one side (or the same on both), already merged.
struct MergeAutoChunkView: View {
    let chunk: MergeChunk
    let spans: [[SyntaxSpan]]
    let oursName: String
    let theirsName: String

    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(tint).frame(width: 3)
            VStack(alignment: .leading, spacing: 0) {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(tint)
                    .padding(.horizontal, 10)
                    .padding(.top, 3)
                MergeLinesView(lines: chunk.automaticResult ?? [], spans: spans, tint: tint, emptyText: String(localized: "Lines removed"))
            }
        }
    }

    private var tint: Color {
        switch chunk.kind {
        case .theirs: MergeColors.theirs
        case .both: MergeColors.result
        default: MergeColors.ours
        }
    }

    private var caption: String {
        switch chunk.kind {
        case .theirs: String(localized: "Changed in \(theirsName) · merged")
        case .both: String(localized: "Changed the same way on both sides · merged")
        default: String(localized: "Changed in \(oursName) · merged")
        }
    }
}
