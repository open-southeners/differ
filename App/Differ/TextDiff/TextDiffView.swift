import DifferKit
import SwiftUI

/// A text diff in unified or side-by-side layout.
struct TextDiffView: View {
    let file: FileDiff
    let rows: DiffRows
    let layout: DiffLayout
    let wrapLines: Bool

    @State private var viewportWidth: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            TextDiffHeader(file: file)
            Divider()
            ScrollView(scrollAxes) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(layout == .unified ? rows.unified : rows.split) { row in
                        TextDiffRowView(row: row, digits: rows.numberDigits, wrapLines: wrapLines)
                    }
                }
                .frame(minWidth: viewportWidth, alignment: .leading)
                .textSelection(.enabled)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
            .background(.background)
        }
    }

    /// Long lines scroll sideways only in the unified layout with wrapping off.
    private var scrollAxes: Axis.Set {
        layout == .unified && !wrapLines ? [.horizontal, .vertical] : .vertical
    }
}
