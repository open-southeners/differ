import SwiftUI
import UniformTypeIdentifiers

/// Sets up a comparison: two sources, or a patch to read.
struct WelcomeView: View {
    @Bindable var session: ComparisonSession

    @State private var isImportingPatch = false
    @State private var isPickingRevisions = false

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                SourceWell(title: String(localized: "Left"), source: $session.left, compareBoth: compareBoth)
                Button("Swap", systemImage: "arrow.left.arrow.right") {
                    swap(&session.left, &session.right)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Swap the left and right sides")
                SourceWell(title: String(localized: "Right"), source: $session.right, compareBoth: compareBoth)
            }

            HStack {
                Button("Open Patch…", systemImage: "doc.text") { isImportingPatch = true }
                Button("Paste Patch", systemImage: "doc.on.clipboard") { pastePatch() }
                Button("Compare Revisions…", systemImage: "arrow.triangle.branch") { isPickingRevisions = true }
                Spacer()
                Button("Compare") {
                    Task { await session.compare() }
                }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!session.canCompare)
            }
        }
        .padding(20)
        .navigationTitle("Differ")
        .dropDestination(for: URL.self) { urls, _ in
            // Two files dropped anywhere fill both sides; a patch file opens directly.
            if urls.count >= 2 {
                Task { await session.compare(urls[0], urls[1]) }
                return true
            }
            if let url = urls.first, ["diff", "patch"].contains(url.pathExtension.lowercased()) {
                Task { await session.openPatch(url) }
                return true
            }
            return false
        }
        .sheet(isPresented: $isPickingRevisions) {
            RevisionPickerSheet { repository, old, new in
                Task { await session.compare(.revision(repository, old), .revision(repository, new)) }
            }
        }
        .fileImporter(isPresented: $isImportingPatch, allowedContentTypes: [.diff, .plainText, .item]) { result in
            if case let .success(url) = result {
                Task { await session.openPatch(url) }
            }
        }
    }

    private func compareBoth(_ urls: [URL]) {
        Task { await session.compare(urls[0], urls[1]) }
    }

    private func pastePatch() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        Task { await session.openPatch(text: text) }
    }
}
