import DifferKit
import SwiftUI

/// The pixel-difference heatmap, with the changed area outlined and controls for how strict the comparison is.
struct DifferenceView: View {
    let result: ImageDiffResult?
    @Binding var threshold: Double
    @Binding var ignoreNoise: Bool
    let fit: Bool

    @State private var showBounds = true

    var body: some View {
        VStack(spacing: 0) {
            if let result {
                ImageStage(fit: fit) {
                    CanvasLayout(canvas: CGSize(width: result.width, height: result.height), fit: fit) {
                        CanvasImage(image: result.heatmap)
                        if showBounds, let bounds = result.changedBounds {
                            ChangedBoundsOutline(bounds: bounds, canvasWidth: result.width)
                                .pixelSize(CGSize(width: result.width, height: result.height))
                        }
                    }
                }
            } else {
                ProgressView("Comparing pixels…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(spacing: 12) {
                Toggle("Outline Changes", isOn: $showBounds)
                    .toggleStyle(.checkbox)
                Toggle("Ignore Compression Noise", isOn: $ignoreNoise)
                    .toggleStyle(.checkbox)
                    .help("Skips the faint speckle and edge ringing that JPEG and other lossy formats leave around shapes")
                Spacer()
                ThresholdSlider(threshold: $threshold)
            }
            .font(.caption)
            .padding(10)
        }
    }
}
