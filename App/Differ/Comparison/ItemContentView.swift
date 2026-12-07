import DifferKit
import SwiftUI

/// Picks the viewer for loaded content.
struct ItemContentView: View {
    let item: CompareItem
    let content: DetailContent
    let layout: DiffLayout
    let wrapLines: Bool

    var body: some View {
        switch content {
        case let .text(file, rows):
            if file.hunks.isEmpty {
                ContentUnavailableView(
                    "No Differences",
                    systemImage: "checkmark.circle",
                    description: Text(file.status == .renamed ? "Only the name changed." : "Both sides have the same text.")
                )
            } else {
                TextDiffView(file: file, rows: rows, layout: layout, wrapLines: wrapLines)
            }
        case let .image(old, new):
            ImageCompareView(old: old, new: new)
        case let .pdf(content):
            PDFCompareView(content: content, layout: layout, wrapLines: wrapLines)
        case let .binary(oldURL, newURL, oldSize, newSize, identical):
            BinaryCompareView(oldURL: oldURL, newURL: newURL, oldSize: oldSize, newSize: newSize, identical: identical)
        case let .unsupported(message):
            ContentUnavailableView("Not Supported Yet", systemImage: "doc.questionmark", description: Text(message))
        }
    }
}
