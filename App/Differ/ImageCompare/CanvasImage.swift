import DifferKit
import SwiftUI

/// An image placed on a `CanvasLayout` at its pixel size.
struct CanvasImage: View {
    let image: CGImage

    var body: some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .interpolation(.medium)
            .pixelSize(CGSize(width: image.width, height: image.height))
    }
}
