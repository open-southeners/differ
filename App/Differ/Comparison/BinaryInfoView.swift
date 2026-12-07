import SwiftUI

/// Shown for files that aren't text or images, with a way into the hex comparison.
struct BinaryInfoView: View {
    let oldSize: Int?
    let newSize: Int?
    let identical: Bool
    /// Nil when the bytes aren't available (a binary file inside a patch).
    let compareAsHex: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(identical ? "Identical Binary Files" : "Binary Files Differ", systemImage: "doc.zipper")
        } description: {
            VStack(spacing: 4) {
                if let oldSize { Text("Left: \(oldSize.formatted(.byteCount(style: .file)))") }
                if let newSize { Text("Right: \(newSize.formatted(.byteCount(style: .file)))") }
                if compareAsHex == nil {
                    Text("The patch doesn't include this file's contents.")
                }
            }
            .monospacedDigit()
        } actions: {
            if let compareAsHex {
                Button("Compare as Hex", systemImage: "number", action: compareAsHex)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
