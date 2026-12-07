import DifferKit
import SwiftUI

/// Compares two images: side by side, swipe, onion skin or pixel difference.
struct ImageCompareView: View {
    let old: LoadedImage?
    let new: LoadedImage?

    @AppStorage(DiffPreferences.imageThresholdKey) private var threshold = ImageDiffOptions.defaultThreshold
    @AppStorage(DiffPreferences.imageIgnoreNoiseKey) private var ignoreNoise = true
    @State private var mode = ImageCompareMode.sideBySide
    @State private var fit = true
    @State private var result: ImageDiffResult?
    @AppStorage(DiffPreferences.showImageMetadataKey) private var showMetadata = true

    private var metadataChanges: [MetadataChange]? {
        guard let old, let new else { return nil }
        return ImageMetadata.changes(from: old.metadata, to: new.metadata)
    }

    private var diffOptions: ImageDiffOptions {
        ImageDiffOptions(threshold: threshold, ignoreNoise: ignoreNoise)
    }

    var body: some View {
        VStack(spacing: 0) {
            ImageCompareBar(
                old: old, new: new, result: result,
                metadataChangeCount: metadataChanges?.count,
                mode: $mode, fit: $fit, showMetadata: $showMetadata
            )
            Divider()
            modeContent
        }
        .task(id: diffOptions) { await computeDifference() }
    }

    @ViewBuilder
    private var modeContent: some View {
        if let old, let new {
            let canvas = CGSize(width: max(old.pixelWidth, new.pixelWidth), height: max(old.pixelHeight, new.pixelHeight))
            switch mode {
            case .sideBySide:
                SideBySideImagesView(old: old, new: new, fit: fit, metadataChanges: showMetadata ? metadataChanges : nil)
            case .swipe:
                SwipeCompareView(old: old, new: new, canvas: canvas, fit: fit)
            case .onionSkin:
                OnionSkinView(old: old, new: new, canvas: canvas, fit: fit)
            case .difference:
                DifferenceView(result: result, threshold: $threshold, ignoreNoise: $ignoreNoise, fit: fit)
            }
        } else {
            SideBySideImagesView(old: old, new: new, fit: fit)
        }
    }

    private func computeDifference() async {
        guard let old, let new else { return }
        let options = diffOptions
        let computed = await Task.detached(priority: .userInitiated) {
            ImageDiffer.compare(old.cgImage, new.cgImage, options: options)
        }.value
        guard !Task.isCancelled else { return }
        result = computed
    }
}
