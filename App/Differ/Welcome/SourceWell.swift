import SwiftUI

/// One side of a new comparison: drop or choose a file or folder, or type/paste text.
struct SourceWell: View {
    let title: String
    @Binding var source: Source?
    /// Called instead of filling this side when two or more files are dropped or chosen at once.
    let compareBoth: ([URL]) -> Void

    @State private var mode = SourceMode.file
    @State private var text = ""
    @State private var isImporting = false
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Picker("Source", selection: $mode) {
                    ForEach(SourceMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }

            Group {
                switch mode {
                case .file: fileWell
                case .text: textWell
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: mode) { _, newMode in
            source = newMode == .text ? .text(text) : nil
        }
        .onChange(of: text) { _, newText in
            if mode == .text { source = .text(newText) }
        }
        .onChange(of: source) { _, newSource in
            // Another part of the window (a drop on the window, a swap) set this side.
            if case let .text(value) = newSource, value != text { mode = .text; text = value }
            if case .file = newSource, mode != .file { mode = .file }
        }
    }

    private var fileWell: some View {
        VStack(spacing: 10) {
            if case let .revision(repository, revision) = source {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(revision.title)
                    .font(.title3.weight(.medium))
                    .lineLimit(1)
                Text(repository.root.path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.head)
            } else if let url = source?.url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text(url.lastPathComponent)
                    .font(.title3.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(url.deletingLastPathComponent().path(percentEncoded: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.head)
                    .multilineTextAlignment(.center)
            } else {
                Image(systemName: "arrow.down.doc")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Drop a file or folder here")
                    .foregroundStyle(.secondary)
            }
            Button(source?.url == nil ? "Choose…" : "Change…") { isImporting = true }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isTargeted ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06), in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isTargeted ? Color.accentColor : Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
        .dropDestination(for: URL.self) { urls, _ in
            take(urls)
        } isTargeted: { isTargeted = $0 }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.item, .folder], allowsMultipleSelection: true) { result in
            if case let .success(urls) = result { take(urls) }
        }
    }

    /// One file fills this side; two or more compare the first two straight away.
    @discardableResult
    private func take(_ urls: [URL]) -> Bool {
        switch urls.count {
        case 0: return false
        case 1: source = .file(urls[0])
        default: compareBoth(urls)
        }
        return true
    }

    private var textWell: some View {
        TextEditor(text: $text)
            .font(.system(size: 12, design: .monospaced))
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8).strokeBorder(.separator)
            }
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Type or paste text")
                        .foregroundStyle(.tertiary)
                        .padding(12)
                        .allowsHitTesting(false)
                }
            }
    }
}
