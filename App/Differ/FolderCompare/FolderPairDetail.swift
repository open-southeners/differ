import DifferKit
import SwiftUI

/// The middle of a folder comparison: the chosen left file against the chosen right file.
struct FolderPairDetail: View {
    let pairing: FolderPairing
    let options: TextDiffOptions
    let layout: DiffLayout
    let wrapLines: Bool

    var body: some View {
        if let item = pairing.item {
            ItemDetailView(item: item, options: options, layout: layout, wrapLines: wrapLines)
                .id(item.id)
        } else {
            ContentUnavailableView(
                "No File Selected", systemImage: "doc.text.magnifyingglass",
                description: Text("Choose a file in either folder. A file on the left is compared with the right file at the same path, or with any right file you choose.")
            )
        }
    }
}
