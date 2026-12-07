import DifferKit
import SwiftUI

/// A line's text with its changed words highlighted.
struct DiffLineText: View {
    let line: DiffLine
    let wrapLines: Bool

    var body: some View {
        Text(attributed)
            .font(.system(size: 12, design: .monospaced))
            .lineLimit(wrapLines ? nil : 1)
            .fixedSize(horizontal: !wrapLines, vertical: true)
            .frame(maxWidth: wrapLines ? .infinity : nil, alignment: .leading)
    }

    private var attributed: AttributedString {
        // Tabs as four spaces keep columns stable in a proportional-free layout.
        let shown = line.text.replacingOccurrences(of: "\t", with: "    ")
        var string = AttributedString(shown.isEmpty ? " " : shown)
        guard !line.inlineChanges.isEmpty, shown.count == line.text.count else { return string }
        let highlight = line.kind == .added ? DiffColors.addedHighlight : DiffColors.removedHighlight
        let characters = string.characters
        for range in line.inlineChanges where range.upperBound <= characters.count {
            let start = characters.index(characters.startIndex, offsetBy: range.lowerBound)
            let end = characters.index(characters.startIndex, offsetBy: range.upperBound)
            string[start ..< end].backgroundColor = highlight
        }
        return string
    }
}
