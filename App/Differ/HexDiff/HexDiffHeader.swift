import DifferKit
import SwiftUI

/// A way back to the summary, plus sizes and how many bytes differ.
struct HexDiffHeader: View {
    let diff: HexDiff?
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button("Summary", systemImage: "chevron.backward", action: close)
                .help("Back to the binary file summary")
            Text("Hex Comparison").font(.headline)
            Spacer()
            if let diff {
                if diff.truncated {
                    Label("Showing the first differences only", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                if diff.alignment == .aligned {
                    Text("Inserted and removed bytes aligned")
                        .foregroundStyle(.secondary)
                        .help("Bytes after an insertion or removal are matched up, so they don't all count as changed")
                }
                Text("L \(diff.oldSize.formatted(.byteCount(style: .file)))").foregroundStyle(DiffColors.removed)
                Text("R \(diff.newSize.formatted(.byteCount(style: .file)))").foregroundStyle(DiffColors.added)
                Text("^[\(diff.changedBytes) byte](inflect: true) differ")
                    .bold()
                    .foregroundStyle(diff.isIdentical ? DiffColors.added : .orange)
            }
        }
        .font(.callout.monospacedDigit())
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
