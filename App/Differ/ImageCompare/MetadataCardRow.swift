import DifferKit
import SwiftUI

/// "Model  Cam One": a field's name and this side's value, or "Not set".
struct MetadataCardRow: View {
    let change: MetadataChange
    let side: MetadataSide

    var body: some View {
        GridRow {
            Text(change.field.key)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.leading)
            Text(value ?? String(localized: "Not set"))
                .monospaced()
                .foregroundStyle(value == nil ? .tertiary : .primary)
                .italic(value == nil)
                .textSelection(.enabled)
        }
        .font(.caption)
        .lineLimit(1)
        .truncationMode(.middle)
        .help("\(change.field.group) › \(change.field.key): \(value ?? String(localized: "Not set"))")
        .accessibilityElement(children: .combine)
    }

    private var value: String? {
        side == .left ? change.old : change.new
    }
}
