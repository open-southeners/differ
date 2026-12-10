import DifferKit
import DifferSyntax
import SwiftUI

/// One side of a side-by-side row; blank when the other side has a line this one lacks.
struct SplitHalfRow: View {
    enum Side { case left, right }

    let line: DiffLine?
    let spans: [SyntaxSpan]
    let side: Side
    let digits: Int
    let wrapLines: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            LineNumberGutter(number: number, digits: digits, background: gutterColor)
            if let line {
                DiffLineText(line: line, spans: spans, wrapLines: true)
                    .lineLimit(wrapLines ? nil : 1)
                    .padding(.horizontal, 8)
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 0.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(background)
    }

    private var number: Int? {
        side == .left ? line?.oldNumber : line?.newNumber
    }

    private var background: Color {
        switch line?.kind {
        case .added: DiffColors.addedBackground
        case .removed: DiffColors.removedBackground
        case .context: .clear
        case nil: DiffColors.emptySide
        }
    }

    private var gutterColor: Color? {
        switch line?.kind {
        case .added: DiffColors.addedGutter
        case .removed: DiffColors.removedGutter
        default: nil
        }
    }
}
