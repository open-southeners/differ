import DifferKit
import SwiftUI

/// A finished comparison: a sidebar of files (when there's more than one) and the selected file's diff.
struct ComparisonView: View {
    @Bindable var session: ComparisonSession
    let comparison: Comparison

    @AppStorage(DiffPreferences.layoutKey) private var layout = DiffLayout.split
    @AppStorage(DiffPreferences.wrapKey) private var wrapLines = true
    @AppStorage(DiffPreferences.syntaxHighlightingKey) private var syntaxHighlighting = true
    @AppStorage(DiffPreferences.ignoreWhitespaceKey) private var ignoreWhitespace = false
    @AppStorage(DiffPreferences.ignoreCaseKey) private var ignoreCase = false
    @AppStorage(DiffPreferences.contextLinesKey) private var contextLines = 3
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var filter = ""
    @AppStorage(DiffPreferences.hideUnchangedFilesKey) private var hideUnchanged = false

    var body: some View {
        Group {
            if let listing = comparison.folders {
                FolderCompareWindowView(listing: listing, options: options, layout: layout, wrapLines: wrapLines, filter: filter) {
                    toolbar
                }
            } else if comparison.isSingleItem, let item = comparison.items.first {
                detail(for: item)
                    .toolbar { toolbar }
            } else {
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    ComparisonSidebar(items: comparison.items, filter: filter, selection: $session.selection)
                        .searchable(text: $filter, placement: .sidebar, prompt: "Filter files")
                        .navigationSplitViewColumnWidth(min: 200, ideal: 280)
                } detail: {
                    if let item = comparison.items.first(where: { $0.id == session.selection }) {
                        detail(for: item)
                    } else if comparison.items.isEmpty {
                        ContentUnavailableView("No Differences", systemImage: "checkmark.circle", description: Text("Both sides have the same files and contents."))
                    } else {
                        ContentUnavailableView("No File Selected", systemImage: "doc.text.magnifyingglass")
                    }
                }
                .toolbar { toolbar }
            }
        }
        // In a repository comparison the revision menus name both sides, so the title only names the repository.
        .navigationTitle(repository?.name ?? comparison.title)
        .environment(\.syntaxHighlighting, syntaxHighlighting)
        // Dropping two files or folders on a comparison replaces it with theirs.
        .dropDestination(for: URL.self) { urls, _ in
            guard urls.count >= 2 else { return false }
            Task { await session.compare(urls[0], urls[1]) }
            return true
        }
    }

    private var repository: GitRepository? {
        if case let (.revision(repository, _), .revision)? = comparison.sources { repository } else { nil }
    }

    private var options: TextDiffOptions {
        TextDiffOptions(ignoreWhitespace: ignoreWhitespace, ignoreCase: ignoreCase, contextLines: contextLines)
    }

    private func detail(for item: CompareItem) -> some View {
        ItemDetailView(item: item, options: options, layout: layout, wrapLines: wrapLines)
            .id(item.id)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button("New Comparison", systemImage: "chevron.backward") { session.startOver() }
                .help("Set up a new comparison")
        }
        if case let (.revision(repository, old), .revision(_, new))? = comparison.sources {
            ToolbarItem(placement: .navigation) {
                RevisionToolbarPickers(session: session, repository: repository, old: old, new: new)
            }
        }
        if comparison.folders != nil {
            ToolbarItem(placement: .primaryAction) {
                FileFilterField(text: $filter)
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Picker("Layout", selection: $layout) {
                ForEach(DiffLayout.allCases) { layout in
                    Label(layout.title, systemImage: layout.symbol).tag(layout)
                }
            }
            .pickerStyle(.segmented)
            .help("Unified or side-by-side layout")

            Menu("Options", systemImage: "line.3.horizontal.decrease.circle") {
                Toggle("Wrap Lines", isOn: $wrapLines)
                Toggle("Syntax Highlighting", isOn: $syntaxHighlighting)
                if comparison.folders != nil {
                    Toggle("Hide Unchanged Files", isOn: $hideUnchanged)
                }
                Divider()
                Toggle("Ignore Whitespace", isOn: $ignoreWhitespace)
                Toggle("Ignore Case", isOn: $ignoreCase)
                Divider()
                Picker("Context", selection: $contextLines) {
                    Text("3 Lines").tag(3)
                    Text("10 Lines").tag(10)
                    Text("Whole File").tag(DiffPreferences.wholeFile)
                }
                .pickerStyle(.inline)
            }
            .help("Diff options")

            Button("Swap Sides", systemImage: "arrow.left.arrow.right") {
                Task { await session.swapSides() }
            }
            .disabled(!session.canSwap)
            .help("Swap the left and right sides")

            ExportPatchButton(session: session, options: options)
        }
    }
}
