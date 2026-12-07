import SwiftUI

/// The area images sit in: a checkerboard, padding, and scrolling when shown at actual size.
struct ImageStage<Content: View>: View {
    let fit: Bool
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(fit ? [] : [.horizontal, .vertical]) {
            content
                .background { Checkerboard() }
                .shadow(color: .black.opacity(0.15), radius: 2)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .defaultScrollAnchor(.center)
        .background(.background.secondary)
    }
}
