import SwiftUI

/// The `@@ -a,b +c,d @@` line that starts each hunk.
struct HunkHeaderRow: View {
    let header: String

    var body: some View {
        Text(header)
            .font(.system(size: 11.5, design: .monospaced))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DiffColors.hunkBackground)
    }
}
