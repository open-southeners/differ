// swift-tools-version: 6.0
import PackageDescription

/// Tree-sitter grammars used as packages: (repository, exact version, product).
let grammarPackages: [(url: String, version: Version, product: String)] = [
    ("https://github.com/alex-pinkus/tree-sitter-swift", "0.7.4-with-generated-files", "TreeSitterSwift"),
    ("https://github.com/tree-sitter/tree-sitter-typescript", "0.23.2", "TreeSitterTypeScript"),
    ("https://github.com/tree-sitter/tree-sitter-go", "0.25.0", "TreeSitterGo"),
    ("https://github.com/tree-sitter/tree-sitter-rust", "0.24.2", "TreeSitterRust"),
    ("https://github.com/tree-sitter/tree-sitter-ruby", "0.23.1", "TreeSitterRuby"),
    ("https://github.com/tree-sitter/tree-sitter-php", "0.25.2", "TreeSitterPHP"),
    ("https://github.com/tree-sitter/tree-sitter-java", "0.23.5", "TreeSitterJava"),
    ("https://github.com/tree-sitter/tree-sitter-c", "0.24.2", "TreeSitterC"),
    ("https://github.com/tree-sitter/tree-sitter-cpp", "0.23.4", "TreeSitterCPP"),
    ("https://github.com/tree-sitter/tree-sitter-c-sharp", "0.24.0", "TreeSitterCSharp"),
    ("https://github.com/tree-sitter/tree-sitter-bash", "0.25.1", "TreeSitterBash"),
    ("https://github.com/tree-sitter/tree-sitter-json", "0.24.8", "TreeSitterJSON"),
    ("https://github.com/tree-sitter/tree-sitter-html", "0.23.2", "TreeSitterHTML"),
    ("https://github.com/tree-sitter-grammars/tree-sitter-toml", "0.7.0", "TreeSitterTOML"),
    ("https://github.com/fwcd/tree-sitter-kotlin", "0.3.8", "TreeSitterKotlin"),
]

/// Grammars kept in `Sources/Grammars`: their own manifests look for `scanner.c` relative to the
/// wrong folder, so as packages they build without their scanner and fail to link.
let vendoredGrammars = ["TreeSitterCSS", "TreeSitterJavaScript", "TreeSitterLua", "TreeSitterPython", "TreeSitterYAML"]

let package = Package(
    name: "DifferKit",
    platforms: [.macOS(.v15)],
    products: [
        // One framework holding both, so the app and its Quick Look extension share a single copy
        // (the grammars are large). Its name differs from the targets', as Xcode requires.
        .library(name: "DifferEngine", type: .dynamic, targets: ["DifferKit", "DifferSyntax"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ChimeHQ/SwiftTreeSitter", exact: "0.25.0"),
    ] + grammarPackages.map { .package(url: $0.url, exact: $0.version) },
    targets: [
        .target(name: "DifferKit"),
        .target(
            name: "DifferSyntax",
            dependencies: ["DifferKit", "SwiftTreeSitter"]
                + grammarPackages.map { .product(name: $0.product, package: packageName($0.url)) }
                + vendoredGrammars.map { .target(name: $0) },
            resources: [.copy("Queries")]
        ),
        .testTarget(name: "DifferKitTests", dependencies: ["DifferKit"]),
        .testTarget(name: "DifferSyntaxTests", dependencies: ["DifferSyntax", "DifferKit"]),
    ] + vendoredGrammars.map { name in
        .target(
            name: name,
            path: "Sources/Grammars/\(name)",
            sources: ["src/parser.c", "src/scanner.c"],
            publicHeadersPath: "include",
            // Generated parser code: its warnings are upstream's to fix, not ours.
            cSettings: [.headerSearchPath("src"), .unsafeFlags(["-w"])]
        )
    },
    cLanguageStandard: .c11
)

/// A package's identity: the last part of its URL.
func packageName(_ url: String) -> String {
    String(url.split(separator: "/").last!)
}
