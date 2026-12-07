import SwiftUI

/// Colours for diff rows, chosen to read well in light and dark appearance.
enum DiffColors {
    static let addedBackground = Color.green.opacity(0.13)
    static let removedBackground = Color.red.opacity(0.13)
    static let addedHighlight = Color.green.opacity(0.38)
    static let removedHighlight = Color.red.opacity(0.38)
    static let addedGutter = Color.green.opacity(0.22)
    static let removedGutter = Color.red.opacity(0.22)
    static let emptySide = Color.secondary.opacity(0.06)
    static let hunkBackground = Color.accentColor.opacity(0.10)
    static let added = Color.green
    static let removed = Color.red
}
