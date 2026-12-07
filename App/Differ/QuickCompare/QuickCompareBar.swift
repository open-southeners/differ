import SwiftUI

/// The panel's title bar, laid out like Quick Look's: close and title on the left, icon buttons on the right.
struct QuickCompareBar: View {
    let title: String
    @Binding var layout: DiffLayout
    /// Only text has a unified or side-by-side layout.
    let showsLayoutToggle: Bool
    let openInWindow: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button("Close", systemImage: "xmark.circle.fill", action: close)
                .help("Close (Space or Esc)")
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            if showsLayoutToggle {
                Button(layoutToggleTitle, systemImage: layoutToggleSymbol) {
                    layout = layout == .split ? .unified : .split
                }
                .help(layoutToggleTitle)
            }
            Button("Open in Differ", systemImage: "arrow.up.forward.app", action: openInWindow)
                .help("Open this comparison in a Differ window")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .font(.title3)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 38)
    }

    private var layoutToggleTitle: String {
        layout == .split ? "Show Unified" : "Show Side by Side"
    }

    private var layoutToggleSymbol: String {
        DiffLayout.allCases.first { $0 != layout }?.symbol ?? "rectangle.split.2x1"
    }
}
