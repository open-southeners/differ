import DifferKit
import SwiftUI

/// A file in one of the folder columns: its status against the other folder, name and subfolder.
struct FolderFileRow: View {
    let entry: FolderEntry

    var body: some View {
        HStack(spacing: 8) {
            StatusBadge(status: entry.status)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(entry.status == .unchanged ? .secondary : .primary)
                if !folder.isEmpty {
                    Text(folder)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
        }
        .help(entry.relativePath)
    }

    private var name: String { (entry.relativePath as NSString).lastPathComponent }
    private var folder: String { (entry.relativePath as NSString).deletingLastPathComponent }
}
