import SwiftUI

/// A compact, fixed-width filter field for the toolbar; the system search field grows to fill the toolbar.
struct FileFilterField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Filter Files", text: $text, prompt: Text("Filter files"))
                .textFieldStyle(.plain)
                .labelsHidden()
            if !text.isEmpty {
                Button("Clear Filter", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .frame(width: 200)
    }
}
