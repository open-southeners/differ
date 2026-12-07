import DifferKit
import SwiftUI

/// A folder comparison in a Differ window: the left folder's files as the sidebar, the two files being compared
/// in the middle with the window's toolbar over them, and the right folder's files in a trailing column.
struct FolderCompareWindowView<Toolbar: ToolbarContent>: View {
    let options: TextDiffOptions
    let layout: DiffLayout
    let wrapLines: Bool
    let filter: String
    @ToolbarContentBuilder let toolbar: () -> Toolbar

    @State private var pairing: FolderPairing
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var showsRightFolder = true

    init(
        listing: FolderListing, options: TextDiffOptions, layout: DiffLayout, wrapLines: Bool, filter: String,
        @ToolbarContentBuilder toolbar: @escaping () -> Toolbar
    ) {
        _pairing = State(initialValue: FolderPairing(listing: listing))
        self.options = options
        self.layout = layout
        self.wrapLines = wrapLines
        self.filter = filter
        self.toolbar = toolbar
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            FolderFileList(folderName: pairing.listing.leftName, files: pairing.listing.leftFiles, filter: filter, selection: $pairing.leftPath)
                .navigationSplitViewColumnWidth(min: 180, ideal: 240, max: 360)
        } detail: {
            FolderPairDetail(pairing: pairing, options: options, layout: layout, wrapLines: wrapLines)
                // Declared on the middle column, so the buttons sit over it rather than over the right folder.
                .toolbar(content: toolbar)
        }
        // On the split view rather than the middle column, the right folder runs the full height of the window
        // with a toolbar section of its own.
        .inspector(isPresented: $showsRightFolder) {
            FolderFileList(folderName: pairing.listing.rightName, files: pairing.listing.rightFiles, filter: filter, selection: $pairing.rightPath)
                .inspectorColumnWidth(min: 180, ideal: 240, max: 360)
                .toolbar {
                    // Stays in the window's toolbar while the right folder is hidden, to bring it back.
                    ToolbarItem(placement: .primaryAction) {
                        Button(showsRightFolder ? "Hide Right Folder" : "Show Right Folder", systemImage: "sidebar.trailing") {
                            showsRightFolder.toggle()
                        }
                        .help(showsRightFolder ? "Hide the right folder's files" : "Show the right folder's files")
                    }
                }
        }
    }
}
