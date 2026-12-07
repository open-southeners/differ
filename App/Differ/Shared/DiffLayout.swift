/// How a text diff is laid out.
enum DiffLayout: String, CaseIterable, Identifiable {
    case unified
    case split

    var id: Self { self }

    var title: String {
        switch self {
        case .unified: String(localized: "Unified")
        case .split: String(localized: "Side by Side")
        }
    }

    var symbol: String {
        switch self {
        case .unified: "rectangle.grid.1x2"
        case .split: "rectangle.split.2x1"
        }
    }
}
