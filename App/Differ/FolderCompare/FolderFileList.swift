import DifferKit
import SwiftUI

/// One folder's files, as an outer column of a folder comparison.
struct FolderFileList: View {
    let folderName: String
    let files: [FolderEntry]
    var filter = ""
    @Binding var selection: String?

    @AppStorage(DiffPreferences.hideUnchangedFilesKey) private var hideUnchanged = false

    var body: some View {
        let shown = visibleFiles
        List(selection: $selection) {
            Section {
                ForEach(shown) { entry in
                    FolderFileRow(entry: entry)
                        .tag(entry.relativePath)
                }
            } header: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(folderName)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("^[\(shown.count) file](inflect: true)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.sidebar)
    }

    /// Files matching the filter, without unchanged ones when they're hidden; the selected file always stays.
    private var visibleFiles: [FolderEntry] {
        let query = filter.trimmingCharacters(in: .whitespaces)
        return files.filter { entry in
            if entry.relativePath == selection { return true }
            if hideUnchanged, entry.status == .unchanged { return false }
            return query.isEmpty || entry.relativePath.localizedStandardContains(query)
        }
    }
}
