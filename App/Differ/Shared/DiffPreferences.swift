import DifferKit
import Foundation

/// Keys and defaults for settings kept in `UserDefaults`.
enum DiffPreferences {
    static let layoutKey = "diffLayout"
    static let wrapKey = "wrapLines"
    static let syntaxHighlightingKey = "syntaxHighlighting"
    static let ignoreWhitespaceKey = "ignoreWhitespace"
    static let ignoreCaseKey = "ignoreCase"
    static let contextLinesKey = "contextLines"
    static let imageThresholdKey = "imageThreshold"
    static let imageIgnoreNoiseKey = "imageIgnoreNoise"
    static let hideUnchangedFilesKey = "hideUnchangedFiles"
    static let showImageMetadataKey = "showImageMetadata"
    /// The repository the Compare Revisions sheet opened last.
    static let lastRepositoryKey = "lastRepository"
    static let finderSpaceCompareKey = "finderSpaceCompare"

    /// Context value meaning "show the whole file".
    static let wholeFile = 1_000_000
}
