/// The ways two images can be compared.
enum ImageCompareMode: String, CaseIterable, Identifiable {
    case sideBySide
    case swipe
    case onionSkin
    case difference

    var id: Self { self }

    var title: String {
        switch self {
        case .sideBySide: String(localized: "Side by Side")
        case .swipe: String(localized: "Swipe")
        case .onionSkin: String(localized: "Onion Skin")
        case .difference: String(localized: "Difference")
        }
    }

    var symbol: String {
        switch self {
        case .sideBySide: "rectangle.split.2x1"
        case .swipe: "slider.horizontal.below.rectangle"
        case .onionSkin: "square.on.square"
        case .difference: "square.stack.3d.down.forward"
        }
    }
}
