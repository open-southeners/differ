import DifferKit
import SwiftUI

/// One file of a patch: its header, then its hunks.
struct PatchFileSection: View {
    let file: FileDiff
    let rows: DiffRows
    let layout: DiffLayout

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            TextDiffHeader(file: file)
            Divider()
            if file.isBinary {
                Text("Binary file")
                    .foregroundStyle(.secondary)
                    .padding(14)
            } else if file.hunks.isEmpty {
                Text(file.status == .renamed ? "Renamed without changes" : "No content changes")
                    .foregroundStyle(.secondary)
                    .padding(14)
            } else {
                ForEach(layout == .unified ? rows.unified : rows.split) { row in
                    TextDiffRowView(row: row, digits: rows.numberDigits, wrapLines: true)
                }
            }
        }
    }
}
