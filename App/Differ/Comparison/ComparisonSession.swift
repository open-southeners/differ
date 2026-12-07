import DifferKit
import Foundation
import Observation

/// The state of one window: the sources being set up, then the comparison being shown.
@MainActor
@Observable
final class ComparisonSession {
    enum Phase {
        case setup
        case loading
        case ready(Comparison)
        case failed(String)
    }

    var left: Source?
    var right: Source?
    var phase: Phase = .setup
    var selection: CompareItem.ID?

    var comparison: Comparison? {
        if case let .ready(comparison) = phase { comparison } else { nil }
    }

    var canCompare: Bool {
        guard let left, let right else { return false }
        return !(left.isEmpty && right.isEmpty)
    }

    var canSwap: Bool { comparison?.sources != nil }

    func compare() async {
        guard let left, let right else { return }
        await run { try ComparisonBuilder.build(left: left, right: right) }
    }

    func compare(_ a: URL, _ b: URL) async {
        await compare(.file(a), .file(b))
    }

    func compare(_ a: Source, _ b: Source) async {
        left = a
        right = b
        await compare()
    }

    /// Compares two revisions of the repository holding `folder`.
    func compare(repository folder: URL, _ old: GitRevision, _ new: GitRevision) async {
        phase = .loading
        do {
            let repository = try await Task.detached { try GitRepository(containing: folder) }.value
            await compare(.revision(repository, old), .revision(repository, new))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func openPatch(_ url: URL) async {
        await run { try ComparisonBuilder.build(patchURL: url) }
    }

    func openPatch(text: String) async {
        await run { try ComparisonBuilder.build(patchText: text, title: String(localized: "Pasted patch")) }
    }

    func swapSides() async {
        guard let sources = comparison?.sources else { return }
        left = sources.right
        right = sources.left
        let selected = selection
        await compare()
        if let selected, comparison?.items.contains(where: { $0.id == selected }) == true {
            selection = selected
        }
    }

    func startOver() {
        phase = .setup
        selection = nil
    }

    /// The whole comparison as a unified diff.
    func patchText(options: TextDiffOptions) async -> String {
        guard let items = comparison?.items else { return "" }
        return await Task.detached(priority: .userInitiated) {
            let files = items.compactMap { item -> FileDiff? in
                switch try? DetailLoader.load(item, options: options) {
                case let .text(file, _):
                    return file.hunks.isEmpty && file.status != .added && file.status != .deleted ? nil : file
                case .image, .pdf, .binary, .unsupported:
                    return Self.binaryFileDiff(for: item)
                case nil:
                    return nil
                }
            }
            return UnifiedDiffWriter.write(Patch(files: files))
        }.value
    }

    nonisolated private static func binaryFileDiff(for item: CompareItem) -> FileDiff? {
        switch item.payload {
        case let .files(old, new, oldName, newName):
            FileDiff(oldPath: old == nil ? nil : oldName, newPath: new == nil ? nil : newName, status: item.status, isBinary: true)
        case let .patch(file):
            file
        case .texts:
            nil
        }
    }

    private func run(_ work: @escaping @Sendable () throws -> Comparison) async {
        phase = .loading
        do {
            let comparison = try await Task.detached(priority: .userInitiated, operation: work).value
            phase = .ready(comparison)
            selection = comparison.items.first?.id
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
