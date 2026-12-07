import DifferKit
import Foundation

/// Two PDFs (or one, when a side is missing), their pages matched up, and a diff of their text.
struct PDFContent: Sendable {
    let old: PDFFile?
    let new: PDFFile?
    let pairs: [PDFPagePair]
    let textDiff: FileDiff
    let textRows: DiffRows

    init(old: PDFFile?, new: PDFFile?, oldName: String?, newName: String?, options: TextDiffOptions) {
        self.old = old
        self.new = new
        pairs = PDFPageAligner.align(old: old?.pageTexts ?? [], new: new?.pageTexts ?? [])
        var file = TextDiffer.fileDiff(
            old: old?.fullText ?? "", new: new?.fullText ?? "",
            oldPath: old == nil ? nil : oldName, newPath: new == nil ? nil : newName, options: options
        )
        file.status = file.hunks.isEmpty ? .unchanged : .modified
        textDiff = file
        textRows = DiffRows(file)
    }

    /// One page as an image, with the document's properties and that page's size as its metadata.
    func pageImage(_ file: PDFFile, page: Int, maxPixels: CGFloat) -> LoadedImage? {
        guard let image = file.render(page: page, maxPixels: maxPixels) else { return nil }
        var metadata = file.metadata
        let size = file.pageSizes[page]
        metadata.values[MetadataField(group: "Page", key: "Size")] =
            "\(Int(size.width.rounded())) × \(Int(size.height.rounded())) pt"
        return LoadedImage(cgImage: image, fileSize: file.data.count, typeIdentifier: "com.adobe.pdf",
                           colorModel: "RGB", metadata: metadata)
    }

    /// Whether a page pair differs: in its text, or failing that, in a low-resolution render.
    func status(of pair: PDFPagePair) -> FileStatus {
        guard let o = pair.old, let n = pair.new, let old, let new else { return pair.old == nil ? .added : .deleted }
        if PDFPageAligner.normalize(old.pageTexts[o]) != PDFPageAligner.normalize(new.pageTexts[n]) { return .modified }
        if old.pageSizes[o] != new.pageSizes[n] { return .modified }
        guard let a = old.render(page: o, maxPixels: 500), let b = new.render(page: n, maxPixels: 500) else { return .modified }
        return ImageDiffer.compare(a, b).changedPixels == 0 ? .unchanged : .modified
    }
}
