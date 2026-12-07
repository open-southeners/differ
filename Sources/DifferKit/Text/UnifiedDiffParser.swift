import Foundation

public enum PatchParseError: Error, Equatable, LocalizedError {
    case notADiff

    public var errorDescription: String? {
        switch self {
        case .notADiff: "This text doesn't contain a unified diff."
        }
    }
}

/// Reads unified diffs: `git diff` output (including renames and binary markers) and plain `diff -u` output.
public enum UnifiedDiffParser {
    public static func parse(_ text: String) throws -> Patch {
        var parser = Parser(lines: splitLines(text))
        let files = parser.run()
        if files.isEmpty { throw PatchParseError.notADiff }
        return Patch(files: files)
    }

    static func splitLines(_ text: String) -> [Substring] {
        var lines = LineBuffer.splitOnNewlines(text).map { Substring($0) }
        if lines.last == "" { lines.removeLast() }
        // Patches saved with Windows line endings.
        return lines.map { $0.hasSuffix("\r") ? $0.dropLast() : $0 }
    }

    private struct Parser {
        let lines: [Substring]
        var index = 0
        var files: [FileDiff] = []

        init(lines: [Substring]) { self.lines = lines }

        mutating func run() -> [FileDiff] {
            while index < lines.count {
                let line = lines[index]
                if line.hasPrefix("diff --git ") {
                    parseGitFile()
                } else if line.hasPrefix("--- "), index + 1 < lines.count, lines[index + 1].hasPrefix("+++ ") {
                    parsePlainFile()
                } else {
                    index += 1
                }
            }
            return files
        }

        // MARK: git-style sections

        mutating func parseGitFile() {
            let header = lines[index]
            index += 1
            let headerPaths = Self.gitHeaderPaths(String(header.dropFirst("diff --git ".count)))
            var oldPath = headerPaths?.a
            var newPath = headerPaths?.b
            var status: FileStatus = .modified
            var isBinary = false
            var extended: [String] = []

            while index < lines.count {
                let line = lines[index]
                if line.hasPrefix("diff --git ") || line.hasPrefix("@@") { break }
                if line.hasPrefix("--- ") {
                    oldPath = Self.filePath(line.dropFirst(4), prefix: "a/")
                    index += 1
                    continue
                }
                if line.hasPrefix("+++ ") {
                    newPath = Self.filePath(line.dropFirst(4), prefix: "b/")
                    index += 1
                    continue
                }
                if line.hasPrefix("new file mode") { status = .added; oldPath = nil }
                else if line.hasPrefix("deleted file mode") { status = .deleted; newPath = nil }
                else if line.hasPrefix("rename from ") { status = .renamed; oldPath = String(line.dropFirst("rename from ".count)) }
                else if line.hasPrefix("rename to ") { status = .renamed; newPath = String(line.dropFirst("rename to ".count)) }
                else if line.hasPrefix("copy from ") { status = .copied; oldPath = String(line.dropFirst("copy from ".count)) }
                else if line.hasPrefix("copy to ") { status = .copied; newPath = String(line.dropFirst("copy to ".count)) }
                else if line.hasPrefix("Binary files ") || line == "GIT binary patch" { isBinary = true }
                if !line.hasPrefix("Binary files "), line != "GIT binary patch" {
                    extended.append(String(line))
                }
                index += 1
                if line == "GIT binary patch" { skipBinaryPatch() }
            }

            let hunks = parseHunks()
            if oldPath == nil, status != .added { status = .added }
            if newPath == nil, status != .deleted { status = .deleted }
            files.append(FileDiff(
                oldPath: oldPath, newPath: newPath, status: status,
                isBinary: isBinary, hunks: hunks, extendedHeaders: extended
            ))
        }

        mutating func skipBinaryPatch() {
            while index < lines.count, !lines[index].hasPrefix("diff --git ") { index += 1 }
        }

        // MARK: plain `diff -u` sections

        mutating func parsePlainFile() {
            let oldPath = Self.filePath(lines[index].dropFirst(4), prefix: "a/")
            let newPath = Self.filePath(lines[index + 1].dropFirst(4), prefix: "b/")
            index += 2
            let hunks = parseHunks()
            let status: FileStatus = oldPath == nil ? .added : newPath == nil ? .deleted
                : oldPath != newPath ? .renamed : .modified
            files.append(FileDiff(oldPath: oldPath, newPath: newPath, status: status, hunks: hunks))
        }

        // MARK: hunks

        mutating func parseHunks() -> [DiffHunk] {
            var hunks: [DiffHunk] = []
            while index < lines.count, let header = Self.hunkHeader(lines[index]) {
                index += 1
                var oldLeft = header.oldCount
                var newLeft = header.newCount
                var oldNumber = header.oldStart
                var newNumber = header.newStart
                var body: [DiffLine] = []

                // Counts tell us where the hunk ends, so lines like "--- x" inside a hunk are read correctly.
                while index < lines.count, oldLeft > 0 || newLeft > 0 {
                    let line = lines[index]
                    if line.hasPrefix("\\") {
                        if !body.isEmpty { body[body.count - 1].missingNewline = true }
                        index += 1
                        continue
                    }
                    let marker = line.first
                    let text = String(line.dropFirst())
                    switch marker {
                    case "+":
                        body.append(DiffLine(kind: .added, text: text, newNumber: newNumber))
                        newNumber += 1; newLeft -= 1
                    case "-":
                        body.append(DiffLine(kind: .removed, text: text, oldNumber: oldNumber))
                        oldNumber += 1; oldLeft -= 1
                    case " ", nil:
                        // Some editors strip the space from blank context lines.
                        body.append(DiffLine(kind: .context, text: text, oldNumber: oldNumber, newNumber: newNumber))
                        oldNumber += 1; newNumber += 1
                        oldLeft -= 1; newLeft -= 1
                    default:
                        // Malformed: stop this hunk rather than misread what follows.
                        oldLeft = 0; newLeft = 0
                        continue
                    }
                    index += 1
                }
                if index < lines.count, lines[index].hasPrefix("\\") {
                    if !body.isEmpty { body[body.count - 1].missingNewline = true }
                    index += 1
                }
                InlineDiffer.annotate(&body)
                hunks.append(DiffHunk(
                    oldStart: header.oldStart, oldCount: header.oldCount,
                    newStart: header.newStart, newCount: header.newCount,
                    section: header.section, lines: body
                ))
            }
            return hunks
        }

        struct HunkHeader {
            var oldStart: Int, oldCount: Int, newStart: Int, newCount: Int, section: String
        }

        static func hunkHeader(_ line: Substring) -> HunkHeader? {
            guard line.hasPrefix("@@ -") else { return nil }
            let body = line.dropFirst(4)
            guard let close = body.range(of: " @@") else { return nil }
            let ranges = body[..<close.lowerBound].split(separator: " ")
            guard ranges.count == 2, ranges[1].hasPrefix("+") else { return nil }
            func parse(_ s: Substring) -> (Int, Int)? {
                let parts = s.split(separator: ",")
                guard let start = Int(parts[0]) else { return nil }
                let count = parts.count > 1 ? Int(parts[1]) : 1
                guard let count else { return nil }
                return (start, count)
            }
            guard let old = parse(ranges[0]), let new = parse(ranges[1].dropFirst()) else { return nil }
            let section = body[close.upperBound...].trimmingCharacters(in: .whitespaces)
            return HunkHeader(oldStart: old.0, oldCount: old.1, newStart: new.0, newCount: new.1, section: section)
        }

        // MARK: paths

        /// A path from a `---`/`+++` line: nil for /dev/null, prefix and timestamp removed.
        static func filePath(_ raw: Substring, prefix: String) -> String? {
            var value = String(raw)
            if value.hasPrefix("\"") {
                value = unquote(value)
            } else if let tab = value.firstIndex(of: "\t") {
                // `diff -u` appends a tab and a timestamp.
                value = String(value[..<tab])
            }
            if value == "/dev/null" { return nil }
            if value.hasPrefix(prefix) { value.removeFirst(prefix.count) }
            return value
        }

        /// The a/ and b/ paths of a `diff --git a/x b/y` line.
        static func gitHeaderPaths(_ rest: String) -> (a: String, b: String)? {
            if rest.hasPrefix("\"") {
                // "a/x y" "b/x y"  or  "a/x" b/y
                guard let end = closingQuote(in: rest) else { return nil }
                let a = unquote(String(rest[...end]))
                let remainder = rest[rest.index(after: end)...].trimmingCharacters(in: .whitespaces)
                let b = remainder.hasPrefix("\"") ? unquote(remainder) : remainder
                return (strip(a, "a/"), strip(b, "b/"))
            }
            // Unquoted: both paths are usually identical, so split in the middle when possible.
            if rest.hasPrefix("a/") {
                let length = rest.count
                if length % 2 == 1 {
                    let mid = rest.index(rest.startIndex, offsetBy: length / 2)
                    let a = String(rest[..<mid])
                    let b = String(rest[rest.index(after: mid)...])
                    if rest[mid] == " ", a.dropFirst(2) == b.dropFirst(2), b.hasPrefix("b/") {
                        return (String(a.dropFirst(2)), String(b.dropFirst(2)))
                    }
                }
                if let split = rest.range(of: " b/", options: .backwards) {
                    return (strip(String(rest[..<split.lowerBound]), "a/"), String(rest[split.upperBound...]))
                }
            }
            guard let space = rest.lastIndex(of: " ") else { return nil }
            return (String(rest[..<space]), String(rest[rest.index(after: space)...]))
        }

        static func strip(_ s: String, _ prefix: String) -> String {
            s.hasPrefix(prefix) ? String(s.dropFirst(prefix.count)) : s
        }

        static func closingQuote(in s: String) -> String.Index? {
            var i = s.index(after: s.startIndex)
            while i < s.endIndex {
                if s[i] == "\\" { i = s.index(i, offsetBy: 2, limitedBy: s.endIndex) ?? s.endIndex; continue }
                if s[i] == "\"" { return i }
                i = s.index(after: i)
            }
            return nil
        }

        /// Reverses git's C-style quoting, including octal escapes for UTF-8 bytes.
        static func unquote(_ s: String) -> String {
            var inner = Substring(s)
            if inner.hasPrefix("\"") { inner = inner.dropFirst() }
            if inner.hasSuffix("\"") { inner = inner.dropLast() }
            var bytes: [UInt8] = []
            var i = inner.startIndex
            while i < inner.endIndex {
                let c = inner[i]
                guard c == "\\", inner.index(after: i) < inner.endIndex else {
                    bytes.append(contentsOf: Array(String(c).utf8))
                    i = inner.index(after: i)
                    continue
                }
                let next = inner.index(after: i)
                let e = inner[next]
                switch e {
                case "n": bytes.append(0x0A); i = inner.index(after: next)
                case "t": bytes.append(0x09); i = inner.index(after: next)
                case "\"": bytes.append(0x22); i = inner.index(after: next)
                case "\\": bytes.append(0x5C); i = inner.index(after: next)
                case "0" ... "7":
                    let end = inner.index(next, offsetBy: 3, limitedBy: inner.endIndex) ?? inner.endIndex
                    if let value = UInt8(inner[next ..< end], radix: 8) {
                        bytes.append(value)
                        i = end
                    } else {
                        bytes.append(UInt8(ascii: "\\")); i = next
                    }
                default:
                    bytes.append(UInt8(ascii: "\\")); i = next
                }
            }
            return String(decoding: bytes, as: UTF8.self)
        }
    }
}
