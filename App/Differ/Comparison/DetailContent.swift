import DifferKit
import Foundation

/// What the detail pane shows for one item, once loaded.
enum DetailContent: Sendable {
    case text(FileDiff, DiffRows)
    case image(old: LoadedImage?, new: LoadedImage?)
    case pdf(PDFContent)
    /// Files that aren't text or images. The URLs are there when the bytes can be read for a hex comparison.
    case binary(old: URL?, new: URL?, oldSize: Int?, newSize: Int?, identical: Bool)
    case unsupported(String)
}
