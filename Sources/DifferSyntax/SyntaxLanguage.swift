import Foundation
import SwiftTreeSitter
import TreeSitterBash
import TreeSitterC
import TreeSitterCPP
import TreeSitterCSharp
import TreeSitterCSS
import TreeSitterGo
import TreeSitterHTML
import TreeSitterJava
import TreeSitterJavaScript
import TreeSitterJSON
import TreeSitterKotlin
import TreeSitterLua
import TreeSitterPHP
import TreeSitterPython
import TreeSitterRuby
import TreeSitterRust
import TreeSitterSwift
import TreeSitterTOML
import TreeSitterTSX
import TreeSitterTypeScript
import TreeSitterYAML

/// A language Differ can highlight, recognised from a file's name.
public enum SyntaxLanguage: String, Sendable, CaseIterable {
    case bash, c, cpp, csharp, css, go, html, java, javascript, json, kotlin, lua, php, python, ruby, rust, swift, toml, tsx, typescript, yaml

    /// The language for a path's file name or extension; nil when it isn't one Differ knows.
    public init?(path: String) {
        let name = (path as NSString).lastPathComponent
        if let language = Self.fileNames[name] {
            self = language
            return
        }
        let ext = (name as NSString).pathExtension.lowercased()
        guard !ext.isEmpty, let language = Self.extensions[ext] else { return nil }
        self = language
    }

    private static let fileNames: [String: SyntaxLanguage] = [
        "Gemfile": .ruby, "Rakefile": .ruby, "Podfile": .ruby, "Fastfile": .ruby, "Brewfile": .ruby,
        ".bashrc": .bash, ".bash_profile": .bash, ".zshrc": .bash, ".zprofile": .bash, ".profile": .bash,
        "Package.resolved": .json, "Cargo.lock": .toml,
    ]

    private static let extensions: [String: SyntaxLanguage] = [
        "sh": .bash, "bash": .bash, "zsh": .bash, "command": .bash,
        "c": .c, "h": .c,
        "cc": .cpp, "cpp": .cpp, "cxx": .cpp, "c++": .cpp, "hh": .cpp, "hpp": .cpp, "hxx": .cpp, "ipp": .cpp,
        "cs": .csharp,
        "css": .css,
        "go": .go,
        "html": .html, "htm": .html, "xhtml": .html,
        "java": .java,
        "js": .javascript, "mjs": .javascript, "cjs": .javascript, "jsx": .javascript,
        "json": .json, "webmanifest": .json, "geojson": .json,
        "kt": .kotlin, "kts": .kotlin,
        "lua": .lua,
        "php": .php, "phtml": .php,
        "py": .python, "pyi": .python, "pyw": .python,
        "rb": .ruby, "rake": .ruby, "gemspec": .ruby,
        "rs": .rust,
        "swift": .swift,
        "toml": .toml,
        "tsx": .tsx,
        "ts": .typescript, "mts": .typescript, "cts": .typescript,
        "yml": .yaml, "yaml": .yaml,
    ]

    var language: Language {
        let pointer: OpaquePointer = switch self {
        case .bash: tree_sitter_bash()
        case .c: tree_sitter_c()
        case .cpp: tree_sitter_cpp()
        case .csharp: tree_sitter_c_sharp()
        case .css: tree_sitter_css()
        case .go: tree_sitter_go()
        case .html: tree_sitter_html()
        case .java: tree_sitter_java()
        case .javascript: tree_sitter_javascript()
        case .json: tree_sitter_json()
        case .kotlin: tree_sitter_kotlin()
        case .lua: tree_sitter_lua()
        case .php: tree_sitter_php()
        case .python: tree_sitter_python()
        case .ruby: tree_sitter_ruby()
        case .rust: tree_sitter_rust()
        case .swift: tree_sitter_swift()
        case .toml: tree_sitter_toml()
        case .tsx: tree_sitter_tsx()
        case .typescript: tree_sitter_typescript()
        case .yaml: tree_sitter_yaml()
        }
        return Language(language: pointer)
    }

    /// The highlight query files, in order: a later pattern wins where two match the same text.
    var queryFiles: [String] {
        switch self {
        case .javascript: ["javascript", "jsx"]
        case .typescript: ["javascript", "typescript"]
        case .tsx: ["javascript", "jsx", "typescript"]
        case .cpp: ["c", "cpp"]
        default: [rawValue]
        }
    }
}
