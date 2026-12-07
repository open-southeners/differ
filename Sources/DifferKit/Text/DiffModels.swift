import Foundation

/// The role a line plays in a diff.
public enum LineKind: Sendable, Hashable {
    case context
    case added
    case removed
}

/// One line of a hunk, with its line numbers on each side.
public struct DiffLine: Sendable, Hashable {
    public var kind: LineKind
    /// The line's text, without its trailing newline.
    public var text: String
    /// 1-based line number in the old text (nil for added lines).
    public var oldNumber: Int?
    /// 1-based line number in the new text (nil for removed lines).
    public var newNumber: Int?
    /// True when this line is the last line of its file and that file does not end with a newline.
    public var missingNewline: Bool
    /// Character ranges (in `Character` offsets into `text`) that changed relative to the paired line.
    public var inlineChanges: [Range<Int>]

    public init(
        kind: LineKind,
        text: String,
        oldNumber: Int? = nil,
        newNumber: Int? = nil,
        missingNewline: Bool = false,
        inlineChanges: [Range<Int>] = []
    ) {
        self.kind = kind
        self.text = text
        self.oldNumber = oldNumber
        self.newNumber = newNumber
        self.missingNewline = missingNewline
        self.inlineChanges = inlineChanges
    }
}

/// A contiguous region of change plus its surrounding context.
public struct DiffHunk: Sendable, Hashable {
    public var oldStart: Int
    public var oldCount: Int
    public var newStart: Int
    public var newCount: Int
    /// Optional text after the closing `@@` (often a function name).
    public var section: String
    public var lines: [DiffLine]

    public init(oldStart: Int, oldCount: Int, newStart: Int, newCount: Int, section: String = "", lines: [DiffLine]) {
        self.oldStart = oldStart
        self.oldCount = oldCount
        self.newStart = newStart
        self.newCount = newCount
        self.section = section
        self.lines = lines
    }

    /// The `@@ -a,b +c,d @@` header line.
    public var header: String {
        func range(_ start: Int, _ count: Int) -> String {
            count == 1 ? "\(start)" : "\(start),\(count)"
        }
        let base = "@@ -\(range(oldStart, oldCount)) +\(range(newStart, newCount)) @@"
        return section.isEmpty ? base : "\(base) \(section)"
    }
}

public enum FileStatus: String, Sendable, Hashable, CaseIterable {
    case added
    case deleted
    case modified
    case renamed
    case copied
    case unchanged
}

/// The diff of one file: what a single `diff --git` section describes.
public struct FileDiff: Sendable, Hashable, Identifiable {
    public var id: String { "\(oldPath ?? "")→\(newPath ?? "")" }

    /// Path on the old side, without `a/` prefix. Nil when the file was added.
    public var oldPath: String?
    /// Path on the new side, without `b/` prefix. Nil when the file was deleted.
    public var newPath: String?
    public var status: FileStatus
    public var isBinary: Bool
    public var hunks: [DiffHunk]
    /// Extended header lines (`index …`, `old mode …`, `similarity index …`).
    public var extendedHeaders: [String]

    public init(
        oldPath: String?,
        newPath: String?,
        status: FileStatus,
        isBinary: Bool = false,
        hunks: [DiffHunk] = [],
        extendedHeaders: [String] = []
    ) {
        self.oldPath = oldPath
        self.newPath = newPath
        self.status = status
        self.isBinary = isBinary
        self.hunks = hunks
        self.extendedHeaders = extendedHeaders
    }

    /// The path to show the user.
    public var displayPath: String {
        switch (oldPath, newPath) {
        case let (old?, new?) where old != new: "\(old) → \(new)"
        case let (_, new?): new
        case let (old?, nil): old
        default: "untitled"
        }
    }

    /// The path whose extension says what kind of file this is.
    public var primaryPath: String? { newPath ?? oldPath }

    public var additions: Int { hunks.reduce(0) { $0 + $1.lines.count { $0.kind == .added } } }
    public var deletions: Int { hunks.reduce(0) { $0 + $1.lines.count { $0.kind == .removed } } }
}

/// A whole patch: any number of file diffs.
public struct Patch: Sendable, Hashable {
    public var files: [FileDiff]
    public init(files: [FileDiff]) { self.files = files }

    public var additions: Int { files.reduce(0) { $0 + $1.additions } }
    public var deletions: Int { files.reduce(0) { $0 + $1.deletions } }
}
