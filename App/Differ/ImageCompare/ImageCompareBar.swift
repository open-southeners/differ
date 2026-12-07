import DifferKit
import SwiftUI

/// Mode picker, zoom, image facts and the pixel-difference summary.
struct ImageCompareBar: View {
    let old: LoadedImage?
    let new: LoadedImage?
    let result: ImageDiffResult?
    /// Nil when there's only one image, so nothing to compare.
    let metadataChangeCount: Int?
    @Binding var mode: ImageCompareMode
    @Binding var fit: Bool
    @Binding var showMetadata: Bool

    var body: some View {
        HStack(spacing: 10) {
            if old != nil, new != nil {
                Picker("Mode", selection: $mode) {
                    ForEach(ImageCompareMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbol).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            Picker("Zoom", selection: $fit) {
                Text("Fit").tag(true)
                Text("Actual Size").tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Spacer(minLength: 8)

            // Drop the per-image chips before anything wraps when space runs short.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    infoChips
                    summary
                }
                summary
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    @ViewBuilder
    private var infoChips: some View {
        if let old { ImageInfoChip(label: String(localized: "L"), tint: DiffColors.removed, image: old) }
        if let new { ImageInfoChip(label: String(localized: "R"), tint: DiffColors.added, image: new) }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            if let result { ImageDiffSummary(result: result) }
            // The metadata cards live in the side-by-side layout.
            if let metadataChangeCount, mode == .sideBySide {
                Toggle(isOn: $showMetadata) {
                    Label(
                        metadataChangeCount == 0
                            ? String(localized: "Metadata")
                            : String(localized: "Metadata (\(metadataChangeCount))"),
                        systemImage: "info.circle"
                    )
                }
                .toggleStyle(.button)
                .help(metadataChangeCount == 0
                    ? String(localized: "Both images have the same metadata")
                    : String(localized: "Show each image's metadata values that differ, by the centre divider"))
            }
        }
        .fixedSize()
    }
}
