import DifferKit
import Foundation

enum HexDiffError: LocalizedError {
    case tooLarge(String)

    var errorDescription: String? {
        switch self {
        case let .tooLarge(name):
            String(localized: "“\(name)” is larger than \(HexDiffer.maxFileSize.formatted(.byteCount(style: .file))), the most a hex comparison handles.")
        }
    }
}

/// Reads both files and compares their bytes. Runs off the main actor.
enum HexDiffLoader {
    static func load(old: URL?, new: URL?) throws -> HexDiff {
        HexDiffer.compare(try read(old), try read(new))
    }

    private static func read(_ url: URL?) throws -> Data {
        guard let url else { return Data() }
        try LazyFiles.shared.materialize(url)
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        if size > HexDiffer.maxFileSize { throw HexDiffError.tooLarge(url.lastPathComponent) }
        return try Data(contentsOf: url, options: .mappedIfSafe)
    }
}
