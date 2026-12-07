import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Unified diff / patch files.
    static let diff = UTType(filenameExtension: "diff", conformingTo: .plainText) ?? .plainText
}

/// A patch file for `fileExporter`.
struct PatchDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.diff, .plainText]

    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        text = configuration.file.regularFileContents.map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
