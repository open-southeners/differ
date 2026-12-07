import DifferKit
import SwiftUI

/// The new image faded over the old one.
struct OnionSkinView: View {
    let old: LoadedImage
    let new: LoadedImage
    let canvas: CGSize
    let fit: Bool

    @State private var opacity = 0.5

    var body: some View {
        VStack(spacing: 0) {
            ImageStage(fit: fit) {
                ZStack(alignment: .topLeading) {
                    CanvasLayout(canvas: canvas, fit: fit) {
                        CanvasImage(image: old.cgImage)
                    }
                    CanvasLayout(canvas: canvas, fit: fit) {
                        CanvasImage(image: new.cgImage)
                    }
                    .opacity(opacity)
                }
            }
            HStack {
                Text("Left")
                Slider(value: $opacity, in: 0 ... 1) {
                    Text("Right image opacity")
                }
                .labelsHidden()
                .frame(maxWidth: 320)
                Text("Right")
            }
            .font(.caption)
            .padding(10)
        }
    }
}
