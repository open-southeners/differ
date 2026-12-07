import DifferKit
import SwiftUI

/// Loads one item and shows it with the view that suits its content.
struct ItemDetailView: View {
    let item: CompareItem
    let options: TextDiffOptions
    let layout: DiffLayout
    let wrapLines: Bool

    @State private var content: DetailContent?
    @State private var error: String?

    var body: some View {
        Group {
            if let error {
                ContentUnavailableView("Couldn't Load", systemImage: "exclamationmark.triangle", description: Text(error))
            } else if let content {
                ItemContentView(item: item, content: content, layout: layout, wrapLines: wrapLines)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: options) {
            let item = item
            let options = options
            do {
                let loaded = try await Task.detached(priority: .userInitiated) {
                    try DetailLoader.load(item, options: options)
                }.value
                guard !Task.isCancelled else { return }
                content = loaded
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
