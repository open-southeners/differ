import DifferKit
import SwiftUI

/// The list of files in a multi-file comparison.
struct ComparisonSidebar: View {
    let items: [CompareItem]
    let filter: String
    @Binding var selection: CompareItem.ID?

    var body: some View {
        List(selection: $selection) {
            Section {
                ForEach(visibleItems) { item in
                    ComparisonSidebarRow(item: item)
                }
            } header: {
                Text("^[\(items.count) file](inflect: true)")
            }
        }
        .listStyle(.sidebar)
    }

    private var visibleItems: [CompareItem] {
        let query = filter.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return items }
        return items.filter { $0.title.localizedStandardContains(query) }
    }
}
