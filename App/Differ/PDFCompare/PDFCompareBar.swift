import DifferKit
import SwiftUI

/// Pages or text, and how many pages differ.
struct PDFCompareBar: View {
    let content: PDFContent
    let statuses: [PDFPagePair.ID: FileStatus]
    @Binding var mode: PDFCompareMode

    var body: some View {
        HStack(spacing: 10) {
            Picker("Mode", selection: $mode) {
                ForEach(PDFCompareMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Spacer()
            Text(summary)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var summary: String {
        let pages = String(localized: "\(content.old?.pageCount ?? 0) → \(content.new?.pageCount ?? 0) pages")
        guard statuses.count == content.pairs.count else {
            return String(localized: "\(pages) · checking \(statuses.count + 1) of \(content.pairs.count)…")
        }
        let changed = statuses.values.filter { $0 != .unchanged }.count
        return changed == 0
            ? String(localized: "\(pages) · no visible differences")
            : String(localized: "\(pages) · \(changed) differ")
    }
}
