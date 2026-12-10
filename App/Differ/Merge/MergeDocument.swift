import DifferKit
import DifferSyntax
import Foundation
import Observation

/// One file being merged: the three versions, the merge's stretches, and how each conflict is resolved.
@MainActor
@Observable
final class MergeDocument {
    enum Phase {
        case loading
        case ready
        case failed(String)
    }

    let request: ToolRequest
    var phase = Phase.loading
    var chunks: [MergeChunk] = []
    var resolutions: [MergeChunk.ID: MergeResolution] = [:]
    var syntax = MergeSyntax.none
    private var encoding = String.Encoding.utf8

    init(request: ToolRequest) {
        self.request = request
    }

    var oursName: String { request.leftName ?? String(localized: "Ours") }
    var theirsName: String { request.rightName ?? String(localized: "Theirs") }
    var fileName: String { request.merged?.lastPathComponent ?? "" }
    /// Where Save writes, in full.
    var filePath: String { request.merged?.path ?? "" }

    var conflicts: [MergeChunk] { chunks.filter { $0.kind == .conflict } }
    var unresolvedCount: Int { conflicts.filter { resolutions[$0.id] == nil }.count }
    var canSave: Bool { if case .ready = phase { unresolvedCount == 0 } else { false } }

    func load() async {
        let request = request
        do {
            // The file being merged has the real name; git's copies of each side are named after it too.
            let language = request.merged.flatMap { SyntaxLanguage(path: $0.lastPathComponent) }
            let (chunks, encoding, syntax) = try await Task.detached(priority: .userInitiated) {
                let ours = try Self.read(request.left)
                let theirs = try Self.read(request.right!)
                // Git has no base when both sides added the file.
                let base = try request.base.flatMap { FileManager.default.fileExists(atPath: $0.path) ? try Self.read($0) : nil }
                let chunks = ThreeWayMerge.merge(base: base?.text ?? "", ours: ours.text, theirs: theirs.text)
                return (chunks, ours.encoding, MergeSyntax(chunks: chunks, language: language))
            }.value
            self.chunks = chunks
            self.syntax = syntax
            self.encoding = encoding
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// The lines a chunk contributes to the result; nil for an unresolved conflict.
    func result(for chunk: MergeChunk) -> [String]? {
        if let automatic = chunk.automaticResult { return automatic }
        switch resolutions[chunk.id] {
        case .ours: return chunk.ours
        case .theirs: return chunk.theirs
        case .oursThenTheirs: return Self.joinBlocks(chunk.ours, chunk.theirs)
        case .theirsThenOurs: return Self.joinBlocks(chunk.theirs, chunk.ours)
        case .base: return chunk.base
        case let .custom(text): return ThreeWayMerge.lines(text)
        case nil: return nil
        }
    }

    /// The spans for the lines `result(for:)` gives; none for text typed by hand.
    func resultSpans(for chunk: MergeChunk) -> [[SyntaxSpan]] {
        switch chunk.kind {
        case .unchanged: return syntax.spans(chunk, .base)
        case .ours, .both: return syntax.spans(chunk, .ours)
        case .theirs: return syntax.spans(chunk, .theirs)
        case .conflict: break
        }
        switch resolutions[chunk.id] {
        case .ours: return syntax.spans(chunk, .ours)
        case .theirs: return syntax.spans(chunk, .theirs)
        case .oursThenTheirs: return syntax.spans(chunk, .ours) + syntax.spans(chunk, .theirs)
        case .theirsThenOurs: return syntax.spans(chunk, .theirs) + syntax.spans(chunk, .ours)
        case .base: return syntax.spans(chunk, .base)
        case .custom, nil: return []
        }
    }

    func resolveAll(_ resolution: MergeResolution) {
        for conflict in conflicts { resolutions[conflict.id] = resolution }
    }

    /// Writes the merged text over the file git asked to be resolved, in the encoding our side had.
    func save() throws {
        guard let merged = request.merged else { return }
        let text = chunks.compactMap(result(for:)).flatMap(\.self).joined()
        guard let data = text.data(using: encoding) ?? text.data(using: .utf8) else { return }
        try data.write(to: merged, options: .atomic)
    }

    /// Two blocks one after the other, with a line break between them if the first lacks one.
    static func joinBlocks(_ first: [String], _ second: [String]) -> [String] {
        guard var last = first.last, !second.isEmpty, !last.hasSuffix("\n") else { return first + second }
        last += "\n"
        return first.dropLast() + [last] + second
    }

    nonisolated static func read(_ url: URL) throws -> TextDecoder.Decoded {
        let data = try Data(contentsOf: url)
        guard !ContentSniffer.looksBinary(data), let decoded = TextDecoder.decode(data) else {
            throw CocoaError(.fileReadCorruptFile, userInfo: [
                NSLocalizedDescriptionKey: String(localized: "“\(url.lastPathComponent)” isn't text, so it can't be merged line by line."),
            ])
        }
        return decoded
    }
}
