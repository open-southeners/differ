import DifferKit
import SwiftUI

/// Sets how different a pixel's colour must look before it counts as changed.
struct ThresholdSlider: View {
    @Binding var threshold: Double

    var body: some View {
        HStack(spacing: 6) {
            Text("Threshold")
            Slider(value: $threshold, in: 0 ... 0.5, step: 0.01) {
                Text("Threshold")
            }
            .labelsHidden()
            .frame(maxWidth: 180)
            Text(threshold, format: .percent.precision(.fractionLength(0)))
                .monospacedDigit()
                .frame(width: 32, alignment: .trailing)
            Button("Reset Threshold", systemImage: "arrow.counterclockwise") {
                threshold = ImageDiffOptions.defaultThreshold
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .disabled(threshold == ImageDiffOptions.defaultThreshold)
        }
        .help("Colour differences at or below this share of the largest possible difference count as unchanged. 0% marks every change.")
    }
}
