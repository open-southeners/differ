import CoreGraphics
import Foundation
import PDFKit

public enum PDFLoadError: Error, LocalizedError {
    case unreadable(String)
    case locked(String)

    public var errorDescription: String? {
        switch self {
        case let .unreadable(name): "Couldn't read “\(name)” as a PDF."
        case let .locked(name): "“\(name)” is password protected."
        }
    }
}

/// A PDF read for comparison: each page's text and size, the document's properties, and pages rendered on demand.
public struct PDFFile: Sendable {
    public let data: Data
    public let pageCount: Int
    /// Each page's text, as PDFKit extracts it; empty for scanned pages.
    public let pageTexts: [String]
    /// Each page's size in points, after its rotation.
    public let pageSizes: [CGSize]
    /// Title, author, creator, producer and dates, plus the page count, as image-style metadata.
    public let metadata: ImageMetadata

    public static func load(data: Data, name: String = "document") throws -> PDFFile {
        guard let document = PDFDocument(data: data) else { throw PDFLoadError.unreadable(name) }
        if document.isLocked { throw PDFLoadError.locked(name) }
        var texts: [String] = []
        var sizes: [CGSize] = []
        for index in 0 ..< document.pageCount {
            guard let page = document.page(at: index) else { continue }
            texts.append(page.string ?? "")
            let box = page.bounds(for: .mediaBox)
            sizes.append(page.rotation % 180 == 0 ? box.size : CGSize(width: box.height, height: box.width))
        }
        return PDFFile(data: data, pageCount: texts.count, pageTexts: texts, pageSizes: sizes,
                       metadata: metadata(of: document, sizes: sizes, fileSize: data.count))
    }

    /// The whole text, each page under a `Page N` line so a text diff shows where changes are.
    public var fullText: String {
        pageTexts.enumerated().map { index, text in
            "── Page \(index + 1) ──\n" + text.trimmingCharacters(in: .whitespacesAndNewlines)
        }.joined(separator: "\n\n") + "\n"
    }

    /// Renders one page on white, its longest side `maxPixels` long.
    public func render(page index: Int, maxPixels: CGFloat) -> CGImage? {
        guard let provider = CGDataProvider(data: data as CFData),
              let document = CGPDFDocument(provider),
              let page = document.page(at: index + 1) else { return nil }
        let size = pageSizes.indices.contains(index) ? pageSizes[index] : page.getBoxRect(.mediaBox).size
        let scale = maxPixels / max(size.width, size.height, 1)
        let width = max(1, Int((size.width * scale).rounded()))
        let height = max(1, Int((size.height * scale).rounded()))
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        // Fits the page's crop box, applying its rotation, into the bitmap.
        let target = CGRect(x: 0, y: 0, width: width, height: height)
        context.concatenate(page.getDrawingTransform(.cropBox, rect: target, rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(page)
        return context.makeImage()
    }

    static func metadata(of document: PDFDocument, sizes: [CGSize], fileSize: Int) -> ImageMetadata {
        var values: [MetadataField: String] = [:]
        func set(_ key: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            values[MetadataField(group: "PDF", key: key)] = value
        }
        let attributes = document.documentAttributes ?? [:]
        func string(_ key: PDFDocumentAttribute) -> String? {
            switch attributes[key] {
            case let text as String: text
            case let date as Date: date.formatted(date: .abbreviated, time: .standard)
            case let list as [String]: list.joined(separator: ", ")
            default: nil
            }
        }
        set("Title", string(.titleAttribute))
        set("Author", string(.authorAttribute))
        set("Subject", string(.subjectAttribute))
        set("Keywords", string(.keywordsAttribute))
        set("Creator", string(.creatorAttribute))
        set("Producer", string(.producerAttribute))
        set("Created", string(.creationDateAttribute))
        set("Modified", string(.modificationDateAttribute))
        set("Version", "\(document.majorVersion).\(document.minorVersion)")
        set("Pages", String(sizes.count))
        set("File Size", "\(ByteCountFormatter.string(fromByteCount: Int64(fileSize), countStyle: .file)) (\(fileSize) bytes)")
        return ImageMetadata(values: values)
    }
}
