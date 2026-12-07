import DifferKit
import SwiftUI

/// A row of both hex dumps, or a note for folded identical rows.
struct HexLineView: View {
    let line: HexDiffLine

    var body: some View {
        switch line {
        case let .row(row):
            HStack(spacing: 0) {
                HexHalfRow(row: row, side: .left)
                Divider()
                HexHalfRow(row: row, side: .right)
            }
        case let .skipped(rows):
            Text("⋯ ^[\(rows) identical row](inflect: true) (\((rows * HexDiffer.bytesPerRow).formatted(.byteCount(style: .memory))))")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DiffColors.hunkBackground)
        }
    }
}
