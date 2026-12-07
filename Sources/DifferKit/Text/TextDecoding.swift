import Foundation
import UniformTypeIdentifiers

/// What kind of comparison suits a file.
public enum ContentKind: Sendable, Hashable {
    case text
    case image
    case pdf
    case binary
}

public enum ContentSniffer {
    /// Image types Image I/O or AppKit can decode, beyond what the type system reports.
    static let extraImageExtensions: Set<String> = ["svg", "webp", "heic", "heif", "avif", "ico", "icns"]

    /// Decides the kind from the file name first, then from the bytes.
    public static func kind(path: String, data: Data?) -> ContentKind {
        let ext = (path as NSString).pathExtension.lowercased()
        if ext == "pdf" { return .pdf }
        if ext == "svg" { return .image }
        if let type = UTType(filenameExtension: ext) {
            if type.conforms(to: .image) || extraImageExtensions.contains(ext) { return .image }
            if type.conforms(to: .pdf) { return .pdf }
        } else if extraImageExtensions.contains(ext) {
            return .image
        }
        guard let data else { return .text }
        if data.starts(with: [0x25, 0x50, 0x44, 0x46]) { return .pdf } // %PDF
        if looksBinary(data) { return .binary }
        return .text
    }

    /// git's rule: a NUL byte in the first 8000 bytes means binary.
    public static func looksBinary(_ data: Data) -> Bool {
        data.prefix(8000).contains(0)
    }
}

public enum TextDecoder {
    public struct Decoded: Sendable, Hashable {
        public var text: String
        public var encoding: String.Encoding
    }

    /// Decodes text, trying UTF-8 (and BOMs) first, then Foundation's encoding detection.
    public static func decode(_ data: Data) -> Decoded? {
        if data.isEmpty { return Decoded(text: "", encoding: .utf8) }
        if data.starts(with: [0xEF, 0xBB, 0xBF]), let s = String(data: data.dropFirst(3), encoding: .utf8) {
            return Decoded(text: s, encoding: .utf8)
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let s = String(data: data, encoding: .utf16) {
            return Decoded(text: s, encoding: .utf16)
        }
        if let s = String(data: data, encoding: .utf8) {
            return Decoded(text: s, encoding: .utf8)
        }
        var converted: NSString?
        var lossy = ObjCBool(false)
        let encoding = NSString.stringEncoding(
            for: data,
            encodingOptions: [.suggestedEncodingsKey: [String.Encoding.windowsCP1252.rawValue, String.Encoding.isoLatin1.rawValue]],
            convertedString: &converted,
            usedLossyConversion: &lossy
        )
        if encoding != 0, let converted {
            return Decoded(text: converted as String, encoding: String.Encoding(rawValue: encoding))
        }
        return nil
    }
}
