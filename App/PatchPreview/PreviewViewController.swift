import AppKit
import DifferKit
import DifferSyntax
import QuickLookUI
import SwiftUI

/// Quick Look for `.diff` and `.patch` files: the patch drawn as a diff instead of plain text.
final class PreviewViewController: NSViewController, QLPreviewingController {
    override func loadView() {
        view = NSView()
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let data = try Data(contentsOf: url)
        let text = TextDecoder.decode(data)?.text ?? ""
        let patch = try? UnifiedDiffParser.parse(text)
        // Parsing each file's code for highlighting can take a moment on a big patch.
        let rows = await Task.detached(priority: .userInitiated) {
            patch?.files.map { DiffRows($0, syntax: DiffSyntax(file: $0)) } ?? []
        }.value
        let hosting = NSHostingView(rootView: PatchPreviewView(patch: patch, rows: rows, rawText: text))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        preferredContentSize = NSSize(width: 1000, height: 700)
    }
}
