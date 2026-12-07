import DifferKit
import SwiftUI

/// A folder comparison in the quick-compare panel: the left folder's files, the two files being compared,
/// and the right folder's files, side by side.
struct FolderCompareView: View {
    let options: TextDiffOptions
    let layout: DiffLayout
    let wrapLines: Bool

    @State private var pairing: FolderPairing

    init(listing: FolderListing, options: TextDiffOptions, layout: DiffLayout, wrapLines: Bool) {
        _pairing = State(initialValue: FolderPairing(listing: listing))
        self.options = options
        self.layout = layout
        self.wrapLines = wrapLines
    }

    var body: some View {
        HSplitView {
            FolderFileList(folderName: pairing.listing.leftName, files: pairing.listing.leftFiles, selection: $pairing.leftPath)
                .frame(minWidth: 180, idealWidth: 230, maxWidth: 360)
            FolderPairDetail(pairing: pairing, options: options, layout: layout, wrapLines: wrapLines)
                .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
            FolderFileList(folderName: pairing.listing.rightName, files: pairing.listing.rightFiles, selection: $pairing.rightPath)
                .frame(minWidth: 180, idealWidth: 230, maxWidth: 360)
        }
    }
}
