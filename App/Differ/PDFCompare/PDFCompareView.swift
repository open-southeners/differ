import DifferKit
import SwiftUI

/// Compares two PDFs page by page, with every image mode, or as text.
struct PDFCompareView: View {
    let content: PDFContent
    let layout: DiffLayout
    let wrapLines: Bool

    @State private var mode = PDFCompareMode.pages
    @State private var imageMode = ImageCompareMode.sideBySide
    @State private var selection: PDFPagePair.ID?
    @State private var statuses: [PDFPagePair.ID: FileStatus] = [:]

    var body: some View {
        VStack(spacing: 0) {
            PDFCompareBar(content: content, statuses: statuses, mode: $mode)
            Divider()
            switch mode {
            case .pages:
                HStack(spacing: 0) {
                    PDFPageList(content: content, statuses: statuses, selection: $selection)
                        .frame(width: 190)
                    Divider()
                    if let pair = selectedPair {
                        PDFPagePairView(content: content, pair: pair, imageMode: $imageMode)
                    } else {
                        ContentUnavailableView("No Pages", systemImage: "doc")
                    }
                }
            case .text:
                if content.textDiff.hunks.isEmpty {
                    ContentUnavailableView("No Text Differences", systemImage: "checkmark.circle",
                                           description: Text("Both documents have the same text. Compare their pages to see visual changes."))
                } else {
                    TextDiffView(file: content.textDiff, rows: content.textRows, layout: layout, wrapLines: wrapLines)
                }
            }
        }
        .task { await findChangedPages() }
    }

    private var selectedPair: PDFPagePair? {
        content.pairs.first { $0.id == selection } ?? content.pairs.first
    }

    /// Checks every page pair in the background, then opens the first changed page if none was picked.
    private func findChangedPages() async {
        let content = content
        for pair in content.pairs {
            let status = await Task.detached(priority: .utility) { content.status(of: pair) }.value
            guard !Task.isCancelled else { return }
            statuses[pair.id] = status
            if selection == nil, status != .unchanged { selection = pair.id }
        }
    }
}
