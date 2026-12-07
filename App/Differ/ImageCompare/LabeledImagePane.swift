import DifferKit
import SwiftUI

/// One image with a caption, for the side-by-side mode; a placeholder when that side has no image.
struct LabeledImagePane: View {
    let title: String
    let tint: Color
    let image: LoadedImage?
    let fit: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(tint)
                .padding(.vertical, 6)
            if let image {
                ImageStage(fit: fit) {
                    CanvasLayout(canvas: CGSize(width: image.pixelWidth, height: image.pixelHeight), fit: fit) {
                        CanvasImage(image: image.cgImage)
                    }
                }
            } else {
                ContentUnavailableView("No Image", systemImage: "photo", description: Text("This side has no file."))
            }
        }
    }
}
