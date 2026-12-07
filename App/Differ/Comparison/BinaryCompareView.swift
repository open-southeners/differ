import SwiftUI

/// A binary file pair: a summary first, and a hex comparison on request.
struct BinaryCompareView: View {
    let oldURL: URL?
    let newURL: URL?
    let oldSize: Int?
    let newSize: Int?
    let identical: Bool

    @State private var showsHex = false

    var body: some View {
        if showsHex {
            HexDiffView(oldURL: oldURL, newURL: newURL) { showsHex = false }
        } else {
            BinaryInfoView(
                oldSize: oldSize, newSize: newSize, identical: identical,
                compareAsHex: oldURL == nil && newURL == nil ? nil : { showsHex = true }
            )
        }
    }
}
