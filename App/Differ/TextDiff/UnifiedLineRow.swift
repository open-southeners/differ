import DifferKit
import DifferSyntax
import SwiftUI

/// One line in the unified layout: both line numbers, a +/− marker and the text.
struct UnifiedLineRow: View {
    let line: DiffLine
    let spans: [SyntaxSpan]
    let digits: Int
    let wrapLines: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            LineNumberGutter(number: line.oldNumber, digits: digits, background: gutterColor)
            LineNumberGutter(number: line.newNumber, digits: digits, background: gutterColor)
            Text(marker)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(markerColor)
                .frame(width: 18)
                .accessibilityHidden(true)
            DiffLineText(line: line, spans: spans, wrapLines: wrapLines)
                .padding(.trailing, 12)
        }
        .padding(.vertical, 0.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var marker: String {
        switch line.kind {
        case .added: "+"
        case .removed: "−"
        case .context: " "
        }
    }

    private var markerColor: Color {
        switch line.kind {
        case .added: DiffColors.added
        case .removed: DiffColors.removed
        case .context: .secondary
        }
    }

    private var background: Color {
        switch line.kind {
        case .added: DiffColors.addedBackground
        case .removed: DiffColors.removedBackground
        case .context: .clear
        }
    }

    private var gutterColor: Color? {
        switch line.kind {
        case .added: DiffColors.addedGutter
        case .removed: DiffColors.removedGutter
        case .context: nil
        }
    }

    private var accessibilityText: String {
        switch line.kind {
        case .added: String(localized: "Added: \(line.text)")
        case .removed: String(localized: "Removed: \(line.text)")
        case .context: line.text
        }
    }
}
