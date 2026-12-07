import DifferKit
import SwiftUI
import UniformTypeIdentifiers

/// Size, format and file size of one side.
struct ImageInfoChip: View {
    let label: String
    let tint: Color
    let image: LoadedImage

    var body: some View {
        HStack(spacing: 6) {
            Text(label).bold().foregroundStyle(tint)
            Text(verbatim: "\(image.pixelWidth)×\(image.pixelHeight)")
            if let format { Text(format).foregroundStyle(.secondary) }
            if let size = image.fileSize {
                Text(size.formatted(.byteCount(style: .file))).foregroundStyle(.secondary)
            }
            if image.hasAlpha {
                Text("Alpha").foregroundStyle(.secondary)
            }
        }
        .font(.caption.monospacedDigit())
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.quaternary, in: .capsule)
        .fixedSize()
    }

    private var format: String? {
        guard let id = image.typeIdentifier, let type = UTType(id) else { return nil }
        return type.preferredFilenameExtension?.uppercased()
    }
}
