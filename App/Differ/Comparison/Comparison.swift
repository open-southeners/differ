import Foundation

/// A finished comparison: what was compared and the items to show.
struct Comparison: Sendable {
    var title: String
    var items: [CompareItem]
    /// The two sources, when the comparison came from them (not from a patch); used to swap sides.
    var sources: (left: Source, right: Source)?
    /// Every file of both folders, unchanged ones included, when two folders were compared.
    var folders: FolderListing?

    var isSingleItem: Bool { items.count == 1 }
}
