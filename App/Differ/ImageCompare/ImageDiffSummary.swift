import DifferKit
import SwiftUI

/// "Identical", or how many pixels changed.
struct ImageDiffSummary: View {
    let result: ImageDiffResult

    var body: some View {
        Group {
            if result.isIdentical {
                Label("Identical", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(DiffColors.added)
            } else {
                Label {
                    Text("\(result.changedFraction, format: .percent.precision(.fractionLength(0 ... 2))) changed")
                } icon: {
                    Image(systemName: "circle.lefthalf.filled")
                }
                .foregroundStyle(.orange)
                .help(helpText)
            }
        }
        .font(.caption.monospacedDigit().bold())
    }

    private var helpText: String {
        var parts = [String(localized: "\(result.changedPixels) of \(result.totalPixels) pixels differ")]
        if result.sizesDiffer { parts.append(String(localized: "The images have different sizes")) }
        return parts.joined(separator: "\n")
    }
}
