import DifferKit
import SwiftUI

/// Both images next to each other; with metadata on, each image's differing values sit by the centre divider.
struct SideBySideImagesView: View {
    let old: LoadedImage?
    let new: LoadedImage?
    let fit: Bool
    /// The differing metadata to show, or nil to hide the cards.
    var metadataChanges: [MetadataChange]? = nil

    var body: some View {
        HStack(spacing: 0) {
            LabeledImagePane(title: String(localized: "Left"), tint: DiffColors.removed, image: old, fit: fit)
                .overlay(alignment: .topTrailing) {
                    if let metadataChanges {
                        MetadataCard(changes: metadataChanges, side: .left)
                            .padding(.top, 36)
                            .padding(.trailing, 12)
                    }
                }
            Divider()
            LabeledImagePane(title: String(localized: "Right"), tint: DiffColors.added, image: new, fit: fit)
                .overlay(alignment: .topLeading) {
                    if let metadataChanges {
                        MetadataCard(changes: metadataChanges, side: .right)
                            .padding(.top, 36)
                            .padding(.leading, 12)
                    }
                }
        }
    }
}
