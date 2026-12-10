/// What a highlighted stretch of code is, coarse enough for one colour each.
public enum SyntaxKind: UInt8, Sendable, CaseIterable {
    case keyword
    case string
    case comment
    case number
    case type
    case function
    case property
    case constant
    case attribute
    case tag

    /// The kind for a highlight query's capture name (`keyword.return`, `string.special`…);
    /// nil for captures left in the plain text colour (variables, punctuation, operators).
    init?(captureName: String) {
        if captureName.hasPrefix("_") { return nil }
        let parts = captureName.split(separator: ".")
        guard let head = parts.first else { return nil }
        let tail = parts.dropFirst().first.map(String.init)
        switch head {
        case "keyword", "conditional", "repeat", "include", "exception", "preproc", "storageclass", "boolean":
            self = .keyword
        case "string", "character", "escape":
            self = .string
        case "comment":
            self = .comment
        case "number", "float":
            self = .number
        case "type", "constructor", "module", "namespace":
            self = .type
        case "function", "method":
            self = .function
        case "property", "field":
            self = .property
        case "constant":
            // `true`, `nil`, `null`, `self`… read as keywords, as Xcode shows them.
            self = tail == "builtin" ? .keyword : .constant
        case "variable":
            switch tail {
            case "builtin": self = .keyword
            case "member": self = .property
            default: return nil
            }
        case "attribute", "label", "decorator", "annotation":
            self = .attribute
        case "tag":
            self = tail == "attribute" ? .attribute : .tag
        default:
            return nil
        }
    }
}

/// A highlighted stretch of one line, in `Character` offsets into the line's text.
public struct SyntaxSpan: Sendable, Hashable {
    public var range: Range<Int>
    public var kind: SyntaxKind

    public init(range: Range<Int>, kind: SyntaxKind) {
        self.range = range
        self.kind = kind
    }
}
