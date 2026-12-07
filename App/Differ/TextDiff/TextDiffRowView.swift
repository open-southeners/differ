import DifferKit
import SwiftUI

/// Draws one row: a hunk header, a unified line, or a side-by-side pair.
struct TextDiffRowView: View {
    let row: DiffRow
    let digits: Int
    let wrapLines: Bool

    var body: some View {
        switch row.content {
        case let .hunk(header):
            HunkHeaderRow(header: header)
        case let .line(line):
            UnifiedLineRow(line: line, digits: digits, wrapLines: wrapLines)
        case let .pair(pair):
            HStack(alignment: .top, spacing: 0) {
                SplitHalfRow(line: pair.left, side: .left, digits: digits, wrapLines: wrapLines)
                Divider()
                SplitHalfRow(line: pair.right, side: .right, digits: digits, wrapLines: wrapLines)
            }
        }
    }
}
