import AppKit
import DifferKit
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
        let hosting = NSHostingView(rootView: PatchPreviewView(patch: patch, rawText: text))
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
