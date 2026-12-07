import SwiftUI

/// Each image's size in pixels, so `CanvasLayout` can scale it with the canvas.
struct PixelSizeKey: LayoutValueKey {
    static let defaultValue: CGSize? = nil
}

extension View {
    func pixelSize(_ size: CGSize) -> some View {
        layoutValue(key: PixelSizeKey.self, value: size)
    }
}

/// Stacks images on a shared canvas anchored top-left, as the pixel diff aligns them,
/// scaled to fit the space offered (or at one point per pixel).
struct CanvasLayout: Layout {
    let canvas: CGSize
    let fit: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard fit, canvas.width > 0, canvas.height > 0 else { return canvas }
        let available = proposal.replacingUnspecifiedDimensions(by: canvas)
        let scale = min(available.width / canvas.width, available.height / canvas.height, maxScale)
        return CGSize(width: canvas.width * scale, height: canvas.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let scale = canvas.width > 0 ? bounds.width / canvas.width : 1
        for subview in subviews {
            let size = subview[PixelSizeKey.self].map { CGSize(width: $0.width * scale, height: $0.height * scale) } ?? bounds.size
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(size))
        }
    }

    /// Small images are enlarged at most this much when fitting.
    private var maxScale: CGFloat { 8 }
}
