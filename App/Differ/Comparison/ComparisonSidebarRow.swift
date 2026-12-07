import SwiftUI

/// A file in the sidebar: its status, name and folder.
struct ComparisonSidebarRow: View {
    let item: CompareItem

    var body: some View {
        HStack(spacing: 8) {
            StatusBadge(status: item.status)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !folder.isEmpty {
                    Text(folder)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
        }
        .help(item.title)
    }

    private var name: String { (item.title as NSString).lastPathComponent }
    private var folder: String { (item.title as NSString).deletingLastPathComponent }
}
