import DifferKit
import SwiftUI

/// A one-letter tag for a file's status, as in `git status --short`.
struct StatusBadge: View {
    let status: FileStatus

    var body: some View {
        Text(letter)
            .font(.caption.monospaced().bold())
            .foregroundStyle(color)
            .frame(width: 18, height: 18)
            .background(color.opacity(0.15), in: .rect(cornerRadius: 4))
            .accessibilityLabel(label)
    }

    private var letter: String {
        switch status {
        case .added: "A"
        case .deleted: "D"
        case .modified: "M"
        case .renamed: "R"
        case .copied: "C"
        case .unchanged: "="
        }
    }

    private var label: String {
        switch status {
        case .added: String(localized: "Added")
        case .deleted: String(localized: "Deleted")
        case .modified: String(localized: "Modified")
        case .renamed: String(localized: "Renamed")
        case .copied: String(localized: "Copied")
        case .unchanged: String(localized: "Unchanged")
        }
    }

    private var color: Color {
        switch status {
        case .added: .green
        case .deleted: .red
        case .modified: .accentColor
        case .renamed, .copied: .orange
        case .unchanged: .secondary
        }
    }
}
