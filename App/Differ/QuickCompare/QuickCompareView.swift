import DifferKit
import SwiftUI

/// The quick-compare panel's content: a compact bar and the comparison, with a way into a full window.
struct QuickCompareView: View {
    let request: LaunchRequest
    let close: () -> Void

    @State private var session = ComparisonSession()
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme

    /// The panel always opens side by side; switching layout here doesn't change the app's setting.
    @State private var layout = DiffLayout.split
    @AppStorage(DiffPreferences.wrapKey) private var wrapLines = true
    @AppStorage(DiffPreferences.syntaxHighlightingKey) private var syntaxHighlighting = true
    @AppStorage(DiffPreferences.ignoreWhitespaceKey) private var ignoreWhitespace = false
    @AppStorage(DiffPreferences.ignoreCaseKey) private var ignoreCase = false
    @AppStorage(DiffPreferences.contextLinesKey) private var contextLines = 3

    var body: some View {
        VStack(spacing: 0) {
            QuickCompareBar(
                title: request.title, layout: $layout, showsLayoutToggle: showsTextItem,
                openInWindow: openInWindow, close: close
            )
            // Like Quick Look, the preview sits in a rounded card inside the window's frame.
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(.rect(cornerRadius: 10))
                .padding([.horizontal, .bottom], 6)
        }
        .background(colorScheme == .dark ? Color(white: 0.08) : Color(white: 0.9))
        .frame(minWidth: 600, minHeight: 360)
        // The bar takes the place of the panel's transparent title bar.
        .ignoresSafeArea(edges: .top)
        .environment(\.syntaxHighlighting, syntaxHighlighting)
        .task { await request.perform(in: session) }
    }

    @ViewBuilder
    private var content: some View {
        switch session.phase {
        case .setup, .loading:
            ProgressView("Comparing…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .failed(message):
            ContentUnavailableView("Couldn't Compare", systemImage: "exclamationmark.triangle", description: Text(message))
        case let .ready(comparison):
            if let listing = comparison.folders {
                FolderCompareView(
                    listing: listing,
                    options: TextDiffOptions(ignoreWhitespace: ignoreWhitespace, ignoreCase: ignoreCase, contextLines: contextLines),
                    layout: layout, wrapLines: wrapLines
                )
            } else if comparison.isSingleItem, let item = comparison.items.first {
                detail(for: item)
            } else if comparison.items.isEmpty {
                ContentUnavailableView("No Differences", systemImage: "checkmark.circle", description: Text("Both sides have the same files and contents."))
            } else {
                HSplitView {
                    ComparisonSidebar(items: comparison.items, filter: "", selection: $session.selection)
                        .frame(minWidth: 180, idealWidth: 240, maxWidth: 360)
                    Group {
                        if let item = comparison.items.first(where: { $0.id == session.selection }) {
                            detail(for: item)
                        } else {
                            ContentUnavailableView("No File Selected", systemImage: "doc.text.magnifyingglass")
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    /// The item the panel is showing: the only one, or the one selected in the sidebar.
    private var shownItem: CompareItem? {
        guard case let .ready(comparison) = session.phase else { return nil }
        if comparison.isSingleItem { return comparison.items.first }
        return comparison.items.first { $0.id == session.selection }
    }

    /// Whether the shown item is text, judged by its file name, so the bar doesn't wait for the file to load.
    private var showsTextItem: Bool {
        // A folder comparison can show any of its files, so the toggle stays.
        if case let .ready(comparison) = session.phase, comparison.folders != nil { return true }
        guard let item = shownItem else { return false }
        switch item.payload {
        case .patch, .texts:
            return true
        case let .files(old, new, _, _):
            return ContentSniffer.kind(path: (new ?? old)?.lastPathComponent ?? "", data: nil) == .text
        }
    }

    private func detail(for item: CompareItem) -> some View {
        ItemDetailView(
            item: item,
            options: TextDiffOptions(ignoreWhitespace: ignoreWhitespace, ignoreCase: ignoreCase, contextLines: contextLines),
            layout: layout,
            wrapLines: wrapLines
        )
        .id(item.id)
    }

    private func openInWindow() {
        openWindow(value: request)
        close()
    }
}
