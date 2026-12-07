import DifferKit
import SwiftUI

/// The file's name and its added/removed line counts.
struct TextDiffHeader: View {
    let file: FileDiff

    var body: some View {
        HStack(spacing: 10) {
            StatusBadge(status: file.status)
            Text(file.displayPath)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Text("+\(file.additions)")
                .foregroundStyle(DiffColors.added)
                .accessibilityLabel("\(file.additions) lines added")
            Text("−\(file.deletions)")
                .foregroundStyle(DiffColors.removed)
                .accessibilityLabel("\(file.deletions) lines removed")
        }
        .font(.callout.monospacedDigit().weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
