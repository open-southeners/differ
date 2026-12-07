import DifferKit
import SwiftUI

/// One image's values for the metadata fields that differ, shown over that image next to the centre divider.
/// Both cards list the same fields in the same order, one line each, so their rows line up across the divider.
struct MetadataCard: View {
    let changes: [MetadataChange]
    let side: MetadataSide

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Metadata")
                .font(.caption.bold())
                .foregroundStyle(tint)
            if changes.isEmpty {
                Text("Same as the other image")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
                        ForEach(changes) { change in
                            MetadataCardRow(change: change, side: side)
                        }
                    }
                }
                .scrollIndicators(.automatic)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(10)
        .frame(width: 250, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(0.35))
        }
        .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
    }

    private var tint: Color {
        side == .left ? DiffColors.removed : DiffColors.added
    }
}
