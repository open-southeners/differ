import DifferKit
import SwiftUI

/// One page pair, rendered sharp enough to zoom, in the image comparison (side by side, swipe, onion skin,
/// difference). The previous pages stay up while the next ones render, so the chosen mode is kept.
struct PDFPagePairView: View {
    let content: PDFContent
    let pair: PDFPagePair
    @Binding var imageMode: ImageCompareMode

    @State private var pages: (old: LoadedImage?, new: LoadedImage?)?

    var body: some View {
        Group {
            if let pages {
                ImageCompareView(old: pages.old, new: pages.new, externalMode: $imageMode)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: pair) {
            let content = content
            let pair = pair
            let rendered = await Task.detached(priority: .userInitiated) {
                (old: content.old.flatMap { file in pair.old.flatMap { content.pageImage(file, page: $0, maxPixels: 1800) } },
                 new: content.new.flatMap { file in pair.new.flatMap { content.pageImage(file, page: $0, maxPixels: 1800) } })
            }.value
            guard !Task.isCancelled else { return }
            pages = rendered
        }
    }
}
