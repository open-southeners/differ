import Foundation
import ImageIO

/// One metadata value, such as `Exif › Date Time Original`.
public struct MetadataField: Sendable, Hashable, Comparable {
    /// The dictionary it came from: `Image` for top-level properties, otherwise `Exif`, `TIFF`, `GPS`, `PNG`, `IPTC`…
    public var group: String
    /// The property name; nested dictionaries are joined with dots.
    public var key: String

    public init(group: String, key: String) {
        self.group = group
        self.key = key
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.group != rhs.group {
            // Top-level image properties first, then groups alphabetically.
            if lhs.group == ImageMetadata.imageGroup { return true }
            if rhs.group == ImageMetadata.imageGroup { return false }
            return lhs.group.localizedStandardCompare(rhs.group) == .orderedAscending
        }
        return lhs.key.localizedStandardCompare(rhs.key) == .orderedAscending
    }
}

/// A metadata value that differs between two images; nil on a side that lacks it.
public struct MetadataChange: Sendable, Hashable, Identifiable {
    public var field: MetadataField
    public var old: String?
    public var new: String?

    public var id: MetadataField { field }
}

/// Image properties (pixel format, colour profile, EXIF, TIFF, GPS, IPTC, PNG text…) flattened to text.
public struct ImageMetadata: Sendable, Hashable {
    static let imageGroup = "Image"

    public var values: [MetadataField: String]

    public init(values: [MetadataField: String] = [:]) {
        self.values = values
    }

    /// Reads the file-level and first-frame properties of an image source.
    public init(source: CGImageSource) {
        var values: [MetadataField: String] = [:]
        if let file = CGImageSourceCopyProperties(source, nil) as? [String: Any] {
            Self.flatten(file, group: Self.imageGroup, prefix: "", into: &values)
        }
        if let frame = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] {
            Self.flatten(frame, group: Self.imageGroup, prefix: "", into: &values)
        }
        if let type = CGImageSourceGetType(source) {
            values[MetadataField(group: Self.imageGroup, key: "Format")] = type as String
        }
        values[MetadataField(group: Self.imageGroup, key: "Frame Count")] = String(CGImageSourceGetCount(source))
        self.values = values
    }

    /// Only the fields whose values differ, including fields present on one side only.
    public static func changes(from old: ImageMetadata, to new: ImageMetadata) -> [MetadataChange] {
        Set(old.values.keys).union(new.values.keys)
            .compactMap { field -> MetadataChange? in
                let a = old.values[field]
                let b = new.values[field]
                return a == b ? nil : MetadataChange(field: field, old: a, new: b)
            }
            .sorted { $0.field < $1.field }
    }

    static func flatten(_ dictionary: [String: Any], group: String, prefix: String, into values: inout [MetadataField: String]) {
        for (rawKey, value) in dictionary {
            if let nested = value as? [String: Any] {
                // `{Exif}`-style keys are groups of their own; other dictionaries nest under the current key.
                if prefix.isEmpty, rawKey.hasPrefix("{"), rawKey.hasSuffix("}") {
                    flatten(nested, group: String(rawKey.dropFirst().dropLast()), prefix: "", into: &values)
                } else {
                    flatten(nested, group: group, prefix: prefix + humanize(rawKey) + ".", into: &values)
                }
                continue
            }
            let field = MetadataField(group: group, key: prefix + humanize(rawKey))
            if rawKey == (kCGImagePropertyFileSize as String), let bytes = (value as? NSNumber)?.int64Value {
                values[field] = "\(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) (\(bytes) bytes)"
            } else {
                values[field] = describe(value)
            }
        }
    }

    static func describe(_ value: Any) -> String {
        switch value {
        case let string as String:
            return string
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return number.boolValue ? "Yes" : "No" }
            return number.stringValue
        case let data as Data:
            return "\(data.count) bytes"
        case let array as [Any]:
            return array.map(describe).joined(separator: ", ")
        default:
            return String(describing: value)
        }
    }

    /// `DateTimeOriginal` → `Date Time Original`, `PixelXDimension` → `Pixel X Dimension`; keeps acronyms like `DPI` together.
    static func humanize(_ key: String) -> String {
        guard !key.contains(" ") else { return key }
        let characters = Array(key)
        var result = ""
        for (index, c) in characters.enumerated() {
            if index > 0, c.isUppercase {
                let previous = characters[index - 1]
                let next = index + 1 < characters.count ? characters[index + 1] : nil
                if previous.isLowercase || previous.isNumber || (previous.isUppercase && next?.isLowercase == true) {
                    result.append(" ")
                }
            }
            result.append(c)
        }
        return result
    }
}
