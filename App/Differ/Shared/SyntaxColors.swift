import AppKit
import DifferSyntax
import SwiftUI

/// Text colours for highlighted code, close to Xcode's default themes, in light and dark appearance.
enum SyntaxColors {
    static func color(for kind: SyntaxKind) -> Color {
        colors[kind] ?? .primary
    }

    private static let colors: [SyntaxKind: Color] = [
        .keyword: dynamic(light: 0xAD3DA4, dark: 0xFF7AB2),
        .string: dynamic(light: 0xC41A16, dark: 0xFF8170),
        .comment: dynamic(light: 0x707F8C, dark: 0x7F8C98),
        .number: dynamic(light: 0x272AD8, dark: 0xD9C97C),
        .type: dynamic(light: 0x0B4F79, dark: 0x5DD8FF),
        .function: dynamic(light: 0x326D74, dark: 0x67B7A4),
        .property: dynamic(light: 0x6C36A9, dark: 0xB281EB),
        .constant: dynamic(light: 0x272AD8, dark: 0xD9C97C),
        .attribute: dynamic(light: 0x815F03, dark: 0xCC9768),
        .tag: dynamic(light: 0x0B4F79, dark: 0x5DD8FF),
    ]

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension EnvironmentValues {
    /// Whether code in diffs and merges is coloured by its syntax (Settings → Comparison, or the Options menu).
    @Entry var syntaxHighlighting = true
}
