import SwiftUI

/// A right-aligned line number, or blank space of the same width.
struct LineNumberGutter: View {
    let number: Int?
    let digits: Int
    let background: Color?

    var body: some View {
        Text(number.map(String.init) ?? "")
            .font(.system(size: 11.5, design: .monospaced))
            .foregroundStyle(.tertiary)
            .frame(width: CGFloat(max(digits, 2)) * 7.5 + 12, alignment: .trailing)
            .padding(.trailing, 6)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(background ?? .clear)
            .accessibilityHidden(true)
    }
}
