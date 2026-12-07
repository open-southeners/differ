import DifferKit
import SwiftUI

/// Sets how different a pixel's colour must look before it counts as changed.
struct ThresholdSlider: View {
    @Binding var threshold: Double
    /// Off where the surrounding row already names the setting, as in Settings.
    var showsTitle = true

    var body: some View {
        HStack(spacing: 6) {
            if showsTitle {
                Text("Threshold")
            }
            // No `step:`: on macOS it draws a tick mark per step, 51 of them crammed under the track.
            // Whole percents come from rounding instead.
            Slider(value: $threshold, in: 0 ... 0.5) {
                Text("Threshold")
            }
            .labelsHidden()
            .frame(maxWidth: 180)
            .onChange(of: threshold) {
                let rounded = (threshold * 100).rounded() / 100
                if rounded != threshold { threshold = rounded }
            }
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
