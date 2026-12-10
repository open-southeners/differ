import DifferKit
@testable import DifferSyntax
import Testing

struct SyntaxHighlighterTests {
    @Test(arguments: SyntaxLanguage.allCases)
    func everyLanguageHasAWorkingQuery(language: SyntaxLanguage) {
        #expect(SyntaxHighlighter.query(for: language) != nil)
    }

    @Test(arguments: [
        (SyntaxLanguage.bash, #"echo "hi" # greet"#, "# greet", SyntaxKind.comment),
        (.c, "int main(void) { return 0; }", "return", .keyword),
        (.cpp, "class Box { public: int size(); };", "class", .keyword),
        (.csharp, "class Box { int Size() { return 1; } }", "return", .keyword),
        (.css, ".box { color: red; } /* note */", "/* note */", .comment),
        (.go, "func main() { return } // done", "// done", .comment),
        (.html, #"<div class="box"><!-- note --></div>"#, "<!-- note -->", .comment),
        (.java, "class Box { int size() { return 1; } }", "return", .keyword),
        (.javascript, "const a = 'b'; // c", "'b'", .string),
        (.json, #"{"name": "Differ", "size": 3}"#, #""Differ""#, .string),
        (.kotlin, "fun size(): Int = 1 // one", "// one", .comment),
        (.lua, "local a = 'b' -- c", "-- c", .comment),
        (.php, "<?php function a() { return 'b'; }", "'b'", .string),
        (.python, "def size(): return 'b'  # c", "# c", .comment),
        (.ruby, "def size; 'b'; end # c", "# c", .comment),
        (.rust, #"fn main() { let a = "b"; }"#, #""b""#, .string),
        (.swift, "func size() -> Int { 1 }", "func", .keyword),
        (.toml, "name = \"Differ\" # c", "# c", .comment),
        (.tsx, #"const a = <div className="b" />;"#, "const", .keyword),
        (.typescript, "let a: number = 1; // c", "// c", .comment),
        (.yaml, "name: Differ # c", "# c", .comment),
    ])
    func everyLanguageHighlightsCode(language: SyntaxLanguage, line: String, fragment: String, expected: SyntaxKind) throws {
        let spans = try #require(SyntaxHighlighter.highlight(lines: [line], language: language)[0])
        #expect(kind(at: fragment, in: line, spans) == expected)
    }

    @Test(arguments: [
        ("Sources/App.swift", SyntaxLanguage.swift),
        ("web/index.TSX", .tsx),
        ("lib/a.mjs", .javascript),
        ("Gemfile", .ruby),
        ("Package.resolved", .json),
        ("include/vector.hpp", .cpp),
        (".github/workflows/build.yml", .yaml),
    ])
    func recognisesLanguagesFromPaths(path: String, language: SyntaxLanguage) {
        #expect(SyntaxLanguage(path: path) == language)
    }

    @Test func leavesUnknownFilesPlain() {
        #expect(SyntaxLanguage(path: "README") == nil)
        #expect(SyntaxLanguage(path: "notes.txt") == nil)
    }

    @Test func highlightsKeywordsStringsAndComments() throws {
        let line = #"let name = "Differ" // the app"#
        let spans = try #require(SyntaxHighlighter.highlight(lines: [line], language: .swift)[0])
        #expect(kind(at: "let", in: line, spans) == .keyword)
        #expect(kind(at: #""Differ""#, in: line, spans) == .string)
        #expect(kind(at: "// the app", in: line, spans) == .comment)
        #expect(kind(at: "name", in: line, spans) == nil)
    }

    @Test func countsCharactersNotUTF16Units() throws {
        // "👋" is two UTF-16 units but one Character: spans after it must still line up.
        let line = #"let 👋 = "é" // ñ"#
        let spans = try #require(SyntaxHighlighter.highlight(lines: [line], language: .swift)[0])
        #expect(kind(at: #""é""#, in: line, spans) == .string)
        #expect(kind(at: "// ñ", in: line, spans) == .comment)
    }

    @Test func knowsAStringStartedOnAnEarlierLine() throws {
        let lines = ["let text = \"\"\"", "    not code", "    \"\"\""]
        let spans = SyntaxHighlighter.highlight(lines: lines, language: .swift, wanted: 1 ... 1)
        #expect(spans.keys.sorted() == [1])
        #expect(kind(at: "not code", in: lines[1], try #require(spans[1])) == .string)
    }

    @Test func highlightsBothSidesOfADiff() throws {
        let old = "def greet():\n    return 'hi'\n"
        let new = "def greet(name):\n    # Say hello\n    return 'hi ' + name\n"
        let file = TextDiffer.fileDiff(old: old, new: new, oldPath: "greet.py", newPath: "greet.py", options: .default)
        let syntax = DiffSyntax(file: file, oldText: old, newText: new)
        let lines = file.hunks.flatMap(\.lines)

        let comment = try #require(lines.first { $0.text.contains("# Say hello") })
        #expect(kind(at: "# Say hello", in: comment.text, syntax.spans(for: comment)) == .comment)
        let removed = try #require(lines.first { $0.kind == .removed && $0.text.contains("return") })
        #expect(kind(at: "return", in: removed.text, syntax.spans(for: removed)) == .keyword)
    }

    @Test func highlightsAPatchWithoutItsFiles() throws {
        let patch = try UnifiedDiffParser.parse("""
        diff --git a/main.go b/main.go
        --- a/main.go
        +++ b/main.go
        @@ -10,3 +10,3 @@ func main() {
         \tx := 1
        -\tfmt.Println("old")
        +\tfmt.Println("new") // changed
         }
        """)
        let file = try #require(patch.files.first)
        let syntax = DiffSyntax(file: file)
        let added = try #require(file.hunks.first?.lines.first { $0.kind == .added })
        #expect(kind(at: #""new""#, in: added.text, syntax.spans(for: added)) == .string)
        #expect(kind(at: "// changed", in: added.text, syntax.spans(for: added)) == .comment)
    }

    /// The kind covering all of `fragment`'s characters in `line`, or nil when they're plain or mixed.
    private func kind(at fragment: String, in line: String, _ spans: [SyntaxSpan]) -> SyntaxKind? {
        guard let range = line.range(of: fragment) else { return nil }
        let start = line.distance(from: line.startIndex, to: range.lowerBound)
        let end = start + fragment.count
        let covering = spans.first { $0.range.lowerBound <= start && $0.range.upperBound >= end }
        return covering?.kind
    }
}

struct MergeSyntaxTests {
    @Test func coloursEachSideOfAConflictInContext() throws {
        let base = "/* settings */\nlet size = 1\n"
        let ours = "/* settings */\nlet size = 2\n"
        let theirs = "/* settings */\nlet size = \"large\"\n"
        let chunks = ThreeWayMerge.merge(base: base, ours: ours, theirs: theirs)
        let conflict = try #require(chunks.first { $0.kind == .conflict })
        let syntax = MergeSyntax(chunks: chunks, language: .swift)

        let theirsSpans = syntax.spans(conflict, .theirs)
        #expect(theirsSpans.count == conflict.theirs.count)
        let line = MergeSyntax.withoutLineBreak(try #require(conflict.theirs.first))
        let string = try #require(line.range(of: "\"large\""))
        let start = line.distance(from: line.startIndex, to: string.lowerBound)
        #expect(theirsSpans[0].contains { $0.kind == .string && $0.range.lowerBound <= start })
        #expect(syntax.spans(conflict, .ours)[0].contains { $0.kind == .keyword })
    }
}

struct PatchSyntaxTests {
    @Test func leavesAHunkThatStartsInsideAStringPlain() throws {
        // The hunk starts in the middle of a multi-line string: its prose isn't code.
        let patch = try UnifiedDiffParser.parse("""
        diff --git a/main.swift b/main.swift
        --- a/main.swift
        +++ b/main.swift
        @@ -20,3 +20,4 @@ let usage = \"\"\"
         Compares two files or folders in this app.
        +With --git, it compares two revisions of a repository.
         \"\"\"
         let x = 1
        """)
        let file = try #require(patch.files.first)
        let syntax = DiffSyntax(file: file)
        let lines = file.hunks.flatMap(\.lines)
        let prose = try #require(lines.first { $0.text.hasPrefix("With --git") })
        #expect(syntax.spans(for: prose).isEmpty)
    }
}
