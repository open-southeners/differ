import DifferKit
import SwiftUI

/// Every file of a patch, one after another, side by side when there's room.
struct PatchPreviewView: View {
    let patch: Patch?
    /// Each file's rows, in the patch's order.
    let rows: [DiffRows]
    let rawText: String

    @State private var width: CGFloat = 0

    var body: some View {
        Group {
            if let patch {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        PatchPreviewSummary(patch: patch)
                        ForEach(patch.files.indices, id: \.self) { index in
                            PatchFileSection(file: patch.files[index], rows: rows[index], layout: width > 900 ? .split : .unified)
                        }
                    }
                }
            } else {
                // Not a diff after all: show it as plain text, as Quick Look would.
                ScrollView {
                    Text(rawText)
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(.background)
    }
}
