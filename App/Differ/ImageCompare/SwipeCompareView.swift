import DifferKit
import SwiftUI

/// The old image over the new one, revealed up to a draggable divider.
struct SwipeCompareView: View {
    let old: LoadedImage
    let new: LoadedImage
    let canvas: CGSize
    let fit: Bool

    @State private var fraction: CGFloat = 0.5
    @State private var width: CGFloat = 1

    var body: some View {
        ImageStage(fit: fit) {
            ZStack(alignment: .topLeading) {
                CanvasLayout(canvas: canvas, fit: fit) {
                    CanvasImage(image: new.cgImage)
                }
                CanvasLayout(canvas: canvas, fit: fit) {
                    CanvasImage(image: old.cgImage)
                }
                .clipShape(LeadingFraction(fraction: fraction))

                Rectangle()
                    .fill(.white)
                    .frame(width: 2)
                    .shadow(radius: 2)
                    .overlay {
                        Image(systemName: "arrow.left.and.right.circle.fill")
                            .font(.title)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.black.opacity(0.7), .white)
                            .shadow(radius: 3)
                    }
                    .offset(x: width * fraction - 1)
                    .accessibilityHidden(true)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max($0, 1) }
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in fraction = min(max(value.location.x / width, 0), 1) }
            )
            .accessibilityElement()
            .accessibilityLabel("Swipe divider")
            .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: fraction = min(fraction + 0.05, 1)
                case .decrement: fraction = max(fraction - 0.05, 0)
                @unknown default: break
                }
            }
        }
        .overlay(alignment: .top) {
            HStack {
                Text("Left").padding(.leading, 24)
                Spacer()
                Text("Right").padding(.trailing, 24)
            }
            .font(.caption.bold())
            .foregroundStyle(.secondary)
            .padding(.top, 2)
        }
        .pointerStyle(.frameResize(position: .trailing))
    }
}
