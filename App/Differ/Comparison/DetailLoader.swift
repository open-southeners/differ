import DifferKit
import DifferSyntax
import Foundation

/// Loads and diffs one item. Runs off the main actor.
enum DetailLoader {
    static func load(_ item: CompareItem, options: TextDiffOptions) throws -> DetailContent {
        switch item.payload {
        case let .patch(file):
            if file.isBinary {
                return .binary(old: nil, new: nil, oldSize: nil, newSize: nil, identical: false)
            }
            return .text(file, DiffRows(file, syntax: DiffSyntax(file: file)))

        case let .texts(old, new, oldName, newName):
            var file = TextDiffer.fileDiff(old: old, new: new, oldPath: oldName, newPath: newName, options: options)
            file.status = file.hunks.isEmpty ? .unchanged : .modified
            return .text(file, DiffRows(file, syntax: DiffSyntax(file: file, oldText: old, newText: new)))

        case let .files(oldURL, newURL, oldName, newName):
            // Files from a git revision are written out on first read.
            try oldURL.map(LazyFiles.shared.materialize)
            try newURL.map(LazyFiles.shared.materialize)
            let oldData = try oldURL.map { try Data(contentsOf: $0) }
            let newData = try newURL.map { try Data(contentsOf: $0) }
            let path = (newURL ?? oldURL)?.lastPathComponent ?? ""
            let kind = ContentSniffer.kind(path: path, data: newData ?? oldData)

            switch kind {
            case .image:
                let old = try oldData.map { try ImageLoader.load(data: $0, name: oldURL?.lastPathComponent ?? "") }
                let new = try newData.map { try ImageLoader.load(data: $0, name: newURL?.lastPathComponent ?? "") }
                return .image(old: old, new: new)
            case .pdf:
                let old = try oldData.map { try PDFFile.load(data: $0, name: oldURL?.lastPathComponent ?? "") }
                let new = try newData.map { try PDFFile.load(data: $0, name: newURL?.lastPathComponent ?? "") }
                return .pdf(PDFContent(old: old, new: new, oldName: oldName, newName: newName, options: options))
            case .binary:
                return .binary(old: oldURL, new: newURL, oldSize: oldData?.count, newSize: newData?.count, identical: oldData == newData)
            case .text:
                guard let oldText = try decode(oldData, oldURL), let newText = try decode(newData, newURL) else {
                    return .binary(old: oldURL, new: newURL, oldSize: oldData?.count, newSize: newData?.count, identical: oldData == newData)
                }
                let file = TextDiffer.fileDiff(
                    old: oldText, new: newText,
                    oldPath: oldURL.map { _ in oldName }, newPath: newURL.map { _ in newName },
                    options: options
                )
                // The files' own names say the language; the names shown may be labels (`--left-name`).
                let syntax = DiffSyntax(file: file, oldText: oldText, newText: newText, language: SyntaxLanguage(path: path))
                return .text(file, DiffRows(file, syntax: syntax))
            }
        }
    }

    /// Decodes one side; a missing side is empty text. Nil when the bytes aren't text.
    private static func decode(_ data: Data?, _ url: URL?) throws -> String? {
        guard let data else { return "" }
        if ContentSniffer.looksBinary(data) { return nil }
        return TextDecoder.decode(data)?.text
    }
}
