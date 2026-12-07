import DifferKit
import Observation

/// Which left and right files of a folder comparison are being compared.
///
/// Choosing a left file pairs it with the file at the same path on the right, if there is one; choosing a right
/// file then compares the left file with that one instead, so renamed or moved files can be compared too.
@MainActor
@Observable
final class FolderPairing {
    let listing: FolderListing

    var leftPath: String? {
        didSet {
            guard leftPath != oldValue, let leftPath else { return }
            rightPath = listing.entry(leftPath)?.newURL != nil ? leftPath : nil
        }
    }
    var rightPath: String?

    init(listing: FolderListing) {
        self.listing = listing
        // Start on the first change; a file only on the right side shows on its own.
        if let first = listing.firstEntry {
            leftPath = first.oldURL == nil ? nil : first.relativePath
            rightPath = first.newURL == nil ? nil : first.relativePath
        }
    }

    var item: CompareItem? { listing.item(left: leftPath, right: rightPath) }
}
