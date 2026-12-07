import DifferKit
import SwiftUI

/// Every page pair, marked as changed, unchanged, added or removed once checked.
struct PDFPageList: View {
    let content: PDFContent
    let statuses: [PDFPagePair.ID: FileStatus]
    @Binding var selection: PDFPagePair.ID?

    var body: some View {
        List(content.pairs, selection: $selection) { pair in
            PDFPageRow(pair: pair, status: statuses[pair.id])
        }
        .listStyle(.sidebar)
    }
}
