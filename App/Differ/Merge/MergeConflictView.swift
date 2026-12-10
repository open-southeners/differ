import DifferKit
import DifferSyntax
import SwiftUI

/// A conflict: both sides next to each other, the ways to resolve it, and the result once chosen.
struct MergeConflictView: View {
    let chunk: MergeChunk
    let number: Int
    let total: Int
    let document: MergeDocument

    @State private var draft: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            HStack(alignment: .top, spacing: 0) {
                side(document.oursName, lines: chunk.ours, spans: document.syntax.spans(chunk, .ours), tint: MergeColors.ours, resolution: .ours)
                Divider()
                side(document.theirsName, lines: chunk.theirs, spans: document.syntax.spans(chunk, .theirs), tint: MergeColors.theirs, resolution: .theirs)
            }
            Divider()
            actions
            if let draft {
                Divider()
                editor(draft)
            } else if let resolution = document.resolutions[chunk.id], let lines = document.result(for: chunk) {
                Divider()
                VStack(alignment: .leading, spacing: 0) {
                    Text(resolution.title(ours: document.oursName, theirs: document.theirsName))
                        .font(.caption)
                        .foregroundStyle(MergeColors.result)
                        .padding(.horizontal, 10)
                        .padding(.top, 4)
                    MergeLinesView(lines: lines, spans: document.resultSpans(for: chunk), tint: MergeColors.result, emptyText: String(localized: "Lines removed"))
                }
            }
        }
        .background(.background)
        .clipShape(.rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isResolved ? MergeColors.result.opacity(0.5) : Color.orange.opacity(0.7)))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private var isResolved: Bool { document.resolutions[chunk.id] != nil }

    private var header: some View {
        HStack {
            Label(String(localized: "Conflict \(number) of \(total)"),
                  systemImage: isResolved ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isResolved ? MergeColors.result : .orange)
                .font(.callout.weight(.semibold))
            Spacer()
            if isResolved {
                Button("Undo Choice") { document.resolutions[chunk.id] = nil }
                    .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func side(_ name: String, lines: [String], spans: [[SyntaxSpan]], tint: Color, resolution: MergeResolution) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(tint)
                Spacer()
                Button(String(localized: "Use \(name)")) { choose(resolution) }
                    .controlSize(.small)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            MergeLinesView(lines: lines, spans: spans, tint: tint, emptyText: String(localized: "Lines removed"))
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button(String(localized: "\(document.oursName), then \(document.theirsName)")) { choose(.oursThenTheirs) }
            Button(String(localized: "\(document.theirsName), then \(document.oursName)")) { choose(.theirsThenOurs) }
            Button("Original") { choose(.base) }
                .help(chunk.base.isEmpty ? String(localized: "Neither side's lines: the original had none here") : chunk.base.joined())
            Spacer()
            Button("Edit…") {
                draft = document.result(for: chunk)?.joined()
                    ?? ThreeWayMerge.conflictMarkers(chunk, oursName: document.oursName, theirsName: document.theirsName)
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func editor(_ text: String) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            TextEditor(text: Binding { draft ?? text } set: { draft = $0 })
                .font(.system(size: 12, design: .monospaced))
                .frame(minHeight: 90)
                .scrollContentBackground(.hidden)
                .background(MergeColors.result.opacity(0.08))
            HStack {
                Button("Cancel") { draft = nil }
                Button("Use This Text") {
                    document.resolutions[chunk.id] = .custom(draft ?? text)
                    draft = nil
                }
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.small)
        }
        .padding(10)
    }

    private func choose(_ resolution: MergeResolution) {
        draft = nil
        document.resolutions[chunk.id] = resolution
    }
}
