/// Compare PDFs page by page as pictures, or by their text.
enum PDFCompareMode: String, CaseIterable, Identifiable {
    case pages
    case text

    var id: Self { self }

    var title: String {
        switch self {
        case .pages: String(localized: "Pages")
        case .text: String(localized: "Text")
        }
    }

    var symbol: String {
        switch self {
        case .pages: "doc.on.doc"
        case .text: "text.alignleft"
        }
    }
}
