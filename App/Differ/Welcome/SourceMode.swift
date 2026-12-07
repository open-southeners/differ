/// Whether a side of a new comparison comes from a file or from typed text.
enum SourceMode: String, CaseIterable, Identifiable {
    case file
    case text

    var id: Self { self }

    var title: String {
        switch self {
        case .file: String(localized: "File or Folder")
        case .text: String(localized: "Text")
        }
    }
}
