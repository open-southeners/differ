import SwiftUI

/// A dashed box around the changed area. `bounds` is in pixels of a canvas `canvasWidth` pixels wide.
struct ChangedBoundsOutline: View {
    let bounds: CGRect
    let canvasWidth: Int

    var body: some View {
        Canvas { context, size in
            let scale = canvasWidth > 0 ? size.width / CGFloat(canvasWidth) : 1
            let rect = CGRect(
                x: bounds.minX * scale, y: bounds.minY * scale,
                width: bounds.width * scale, height: bounds.height * scale
            )
            // Keep tiny changes visible.
            .insetBy(dx: -3, dy: -3)
            context.stroke(Path(rect), with: .color(.cyan), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
