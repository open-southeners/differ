import DifferKit
import SwiftUI
import UniformTypeIdentifiers

/// Saves the comparison as a `.diff` file, or copies it.
struct ExportPatchButton: View {
    let session: ComparisonSession
    let options: TextDiffOptions

    @State private var document: PatchDocument?
    @State private var isExporting = false

    var body: some View {
        Menu("Export", systemImage: "square.and.arrow.up") {
            Button("Save Patch…") {
                Task {
                    document = PatchDocument(text: await session.patchText(options: options))
                    isExporting = true
                }
            }
            Button("Copy Patch") {
                Task {
                    let text = await session.patchText(options: options)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
            }
        }
        .help("Export the differences as a unified diff")
        .fileExporter(
            isPresented: $isExporting,
            document: document,
            contentType: .diff,
            defaultFilename: "changes.diff"
        ) { _ in
            document = nil
        }
    }
}
