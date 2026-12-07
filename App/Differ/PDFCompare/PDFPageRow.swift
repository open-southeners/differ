import DifferKit
import SwiftUI

/// "Page 3", or "Page 3 → 4" when pages moved, with the pair's status.
struct PDFPageRow: View {
    let pair: PDFPagePair
    /// Nil while the pair is still being checked.
    let status: FileStatus?

    var body: some View {
        HStack(spacing: 8) {
            if let status {
                StatusBadge(status: status)
            } else {
                ProgressView().controlSize(.mini).frame(width: 16)
            }
            Text(title)
                .foregroundStyle(status == .unchanged ? .secondary : .primary)
                .monospacedDigit()
        }
    }

    private var title: String {
        switch (pair.old, pair.new) {
        case let (o?, n?) where o == n: String(localized: "Page \(n + 1)")
        case let (o?, n?): String(localized: "Page \(o + 1) → \(n + 1)")
        case let (o?, nil): String(localized: "Page \(o + 1) (removed)")
        case let (nil, n?): String(localized: "Page \(n + 1) (added)")
        default: ""
        }
    }
}
