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
        case let .line(line, spans):
            UnifiedLineRow(line: line, spans: spans, digits: digits, wrapLines: wrapLines)
        case let .pair(pair, left, right):
            HStack(alignment: .top, spacing: 0) {
                SplitHalfRow(line: pair.left, spans: left, side: .left, digits: digits, wrapLines: wrapLines)
                Divider()
                SplitHalfRow(line: pair.right, spans: right, side: .right, digits: digits, wrapLines: wrapLines)
            }
        }
    }
}
