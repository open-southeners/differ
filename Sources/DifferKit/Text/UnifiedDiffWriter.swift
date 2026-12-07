import Foundation

/// Writes diffs in the unified format `git apply` and `patch` understand.
public enum UnifiedDiffWriter {
    public static func write(_ patch: Patch) -> String {
        patch.files.map { write($0) }.joined()
    }

    public static func write(_ file: FileDiff) -> String {
        var out = ""
        let a = file.oldPath.map { quote("a/" + $0) } ?? "/dev/null"
        let b = file.newPath.map { quote("b/" + $0) } ?? "/dev/null"
        let headerA = quote("a/" + (file.oldPath ?? file.newPath ?? ""))
        let headerB = quote("b/" + (file.newPath ?? file.oldPath ?? ""))
        out += "diff --git \(headerA) \(headerB)\n"

        var headers = file.extendedHeaders
        if headers.isEmpty {
            switch file.status {
            case .added: headers = ["new file mode 100644"]
            case .deleted: headers = ["deleted file mode 100644"]
            case .renamed:
                if let old = file.oldPath, let new = file.newPath {
                    headers = ["rename from \(old)", "rename to \(new)"]
                }
            default: break
            }
        }
        for header in headers { out += header + "\n" }

        if file.isBinary {
            out += "Binary files \(a) and \(b) differ\n"
            return out
        }
        guard !file.hunks.isEmpty else { return out }

        out += "--- \(a)\n"
        out += "+++ \(b)\n"
        for hunk in file.hunks {
            out += hunk.header + "\n"
            for line in hunk.lines {
                let prefix = switch line.kind {
                case .context: " "
                case .added: "+"
                case .removed: "-"
                }
                out += prefix + line.text + "\n"
                if line.missingNewline { out += "\\ No newline at end of file\n" }
            }
        }
        return out
    }

    /// Quotes a path the way git does when it holds spaces, quotes or control characters.
    static func quote(_ path: String) -> String {
        // git only quotes for control characters, quotes and backslashes; spaces are left as is.
        guard path.contains(where: { $0 == "\"" || $0 == "\\" || $0 == "\t" || $0 == "\n" }) else { return path }
        var escaped = ""
        for c in path {
            switch c {
            case "\"": escaped += "\\\""
            case "\\": escaped += "\\\\"
            case "\t": escaped += "\\t"
            case "\n": escaped += "\\n"
            default: escaped.append(c)
            }
        }
        return "\"\(escaped)\""
    }
}
