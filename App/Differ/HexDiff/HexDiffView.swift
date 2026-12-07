import DifferKit
import SwiftUI

/// Two binary files as side-by-side hex dumps, showing only the rows that differ and a little context.
struct HexDiffView: View {
    let oldURL: URL?
    let newURL: URL?
    let close: () -> Void

    @State private var diff: HexDiff?
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            HexDiffHeader(diff: diff, close: close)
            Divider()
            if let error {
                ContentUnavailableView("Couldn't Compare", systemImage: "exclamationmark.triangle", description: Text(error))
            } else if let diff {
                if diff.isIdentical {
                    ContentUnavailableView("Identical Bytes", systemImage: "checkmark.circle", description: Text("Both files have exactly the same contents."))
                } else {
                    ScrollView([.horizontal, .vertical]) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(diff.lines.indices, id: \.self) { index in
                                HexLineView(line: diff.lines[index])
                            }
                        }
                        .textSelection(.enabled)
                        .padding(.vertical, 4)
                    }
                    .background(.background)
                }
            } else {
                ProgressView("Comparing bytes…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            let old = oldURL
            let new = newURL
            do {
                diff = try await Task.detached(priority: .userInitiated) {
                    try HexDiffLoader.load(old: old, new: new)
                }.value
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
