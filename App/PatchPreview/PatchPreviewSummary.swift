import DifferKit
import SwiftUI

/// "3 files changed  +12 −4" at the top of a patch preview.
struct PatchPreviewSummary: View {
    let patch: Patch

    var body: some View {
        HStack(spacing: 10) {
            Text("^[\(patch.files.count) file](inflect: true) changed")
                .font(.headline)
            Spacer()
            Text("+\(patch.additions)").foregroundStyle(DiffColors.added)
            Text("−\(patch.deletions)").foregroundStyle(DiffColors.removed)
        }
        .font(.callout.monospacedDigit().weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
