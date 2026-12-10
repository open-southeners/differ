import DifferKit
import SwiftUI

/// Resolves one file's merge conflicts, for `git mergetool` and Tower, and saves the result over the file.
struct MergeView: View {
    @State private var document: MergeDocument
    @State private var current: MergeChunk.ID?
    @Environment(\.dismiss) private var dismiss
    @State private var saveError: String?
    @AppStorage(DiffPreferences.syntaxHighlightingKey) private var syntaxHighlighting = true

    init(request: ToolRequest) {
        _document = State(initialValue: MergeDocument(request: request))
    }

    var body: some View {
        content
            .navigationTitle(String(localized: "Merge \(document.fileName)"))
            .navigationSubtitle(String(localized: "\(document.oursName) ← \(document.theirsName) · \(document.filePath)"))
            .toolbar { toolbar }
            .environment(\.syntaxHighlighting, syntaxHighlighting)
            .task { await document.load() }
            .alert("Couldn't Save", isPresented: Binding { saveError != nil } set: { if !$0 { saveError = nil } }) {
                Button("OK") {}
            } message: {
                Text(saveError ?? "")
            }
    }

    @ViewBuilder
    private var content: some View {
        switch document.phase {
        case .loading:
            ProgressView("Merging…").frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .failed(message):
            ContentUnavailableView("Can't Merge", systemImage: "exclamationmark.triangle", description: Text(message))
        case .ready:
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(document.chunks) { chunk in
                            chunkView(chunk).id(chunk.id)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .background(.background)
                .onChange(of: current) { _, id in
                    guard let id else { return }
                    withAnimation { proxy.scrollTo(id, anchor: .top) }
                }
            }
        }
    }

    @ViewBuilder
    private func chunkView(_ chunk: MergeChunk) -> some View {
        switch chunk.kind {
        case .unchanged:
            MergeUnchangedView(lines: chunk.base, spans: document.resultSpans(for: chunk))
        case .ours, .theirs, .both:
            MergeAutoChunkView(chunk: chunk, spans: document.resultSpans(for: chunk), oursName: document.oursName, theirsName: document.theirsName)
        case .conflict:
            let conflicts = document.conflicts
            MergeConflictView(
                chunk: chunk,
                number: (conflicts.firstIndex { $0.id == chunk.id } ?? 0) + 1,
                total: conflicts.count,
                document: document
            )
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Text(status)
                .foregroundStyle(document.unresolvedCount == 0 ? MergeColors.result : .orange)
                .monospacedDigit()
                .padding(.horizontal, 8)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            ControlGroup {
                Button("Previous Conflict", systemImage: "chevron.up") { step(-1) }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                Button("Next Conflict", systemImage: "chevron.down") { step(1) }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            }
            .disabled(document.conflicts.isEmpty)
            Menu("Resolve All", systemImage: "checklist") {
                Button(String(localized: "Use \(document.oursName) Everywhere")) { document.resolveAll(.ours) }
                Button(String(localized: "Use \(document.theirsName) Everywhere")) { document.resolveAll(.theirs) }
                Divider()
                Button("Clear All Choices") { document.resolutions.removeAll() }
            }
            .disabled(document.conflicts.isEmpty)
            Button("Cancel Merge", systemImage: "xmark") { dismiss() }
                .help("Close without saving; git keeps the file as conflicted")
            Button("Save", systemImage: "checkmark") { save() }
                .keyboardShortcut("s")
                .disabled(!document.canSave)
                .help(document.canSave ? String(localized: "Save to \(document.filePath) and close") : String(localized: "Resolve every conflict first"))
        }
    }

    private var status: String {
        let total = document.conflicts.count
        if case .ready = document.phase {
            if total == 0 { return String(localized: "No conflicts") }
            return document.unresolvedCount == 0
                ? String(localized: "All \(total) conflicts resolved")
                : String(localized: "\(document.unresolvedCount) of \(total) conflicts left")
        }
        return ""
    }

    /// Moves to the previous or next conflict, preferring unresolved ones.
    private func step(_ direction: Int) {
        let ids = document.conflicts.map(\.id)
        guard !ids.isEmpty else { return }
        let index = current.flatMap { ids.firstIndex(of: $0) } ?? (direction > 0 ? -1 : ids.count)
        let next = index + direction
        guard ids.indices.contains(next) else { return }
        current = ids[next]
    }

    private func save() {
        do {
            try document.save()
            document.request.notifyMergeSaved()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
