import AppKit
import Foundation
import Testing
@testable import DifferKit

@Suite("PDF")
struct PDFTests {
    /// A PDF with one page per string, each page showing that text.
    static func makePDF(_ pages: [String]) -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 300, height: 200)
        let consumer = CGDataConsumer(data: data as CFMutableData)!
        let context = CGContext(consumer: consumer, mediaBox: &box, nil)!
        for text in pages {
            context.beginPDFPage(nil)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 18)]).draw(at: CGPoint(x: 20, y: 100))
            NSGraphicsContext.restoreGraphicsState()
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    @Test func readsPagesAndText() throws {
        let file = try PDFFile.load(data: Self.makePDF(["Hello one", "Hello two"]))
        #expect(file.pageCount == 2)
        #expect(file.pageTexts[1].contains("Hello two"))
        #expect(file.pageSizes[0] == CGSize(width: 300, height: 200))
        #expect(file.fullText.contains("── Page 2 ──\nHello two"))
        #expect(file.metadata.values[MetadataField(group: "PDF", key: "Pages")] == "2")
        let image = try #require(file.render(page: 0, maxPixels: 600))
        #expect(image.width == 600)
        #expect(image.height == 400)
    }

    @Test func samePageCountPairsByPosition() {
        let pairs = PDFPageAligner.align(old: ["a", "b", "c"], new: ["a", "x", "c"])
        #expect(pairs == [PDFPagePair(old: 0, new: 0), PDFPagePair(old: 1, new: 1), PDFPagePair(old: 2, new: 2)])
    }

    @Test func insertedPageKeepsLaterPagesPaired() {
        let pairs = PDFPageAligner.align(old: ["a", "b", "c"], new: ["a", "new", "b", "c"])
        #expect(pairs == [
            PDFPagePair(old: 0, new: 0), PDFPagePair(old: nil, new: 1),
            PDFPagePair(old: 1, new: 2), PDFPagePair(old: 2, new: 3),
        ])
    }

    @Test func removedAndEditedPages() {
        // The second page removed and the third edited: the edited page stands against its old version.
        let pairs = PDFPageAligner.align(
            old: ["intro", "terms of sale", "price list for 2026", "end"],
            new: ["intro", "price list for 2027", "end"]
        )
        #expect(pairs == [
            PDFPagePair(old: 0, new: 0), PDFPagePair(old: 1, new: nil),
            PDFPagePair(old: 2, new: 1), PDFPagePair(old: 3, new: 2),
        ])
    }

    @Test func spacingDoesNotCountAsAChange() {
        let pairs = PDFPageAligner.align(old: ["one  two\nthree", "x"], new: ["one two three"])
        #expect(pairs.first == PDFPagePair(old: 0, new: 0))
    }
}
