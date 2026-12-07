import DifferKit
import SwiftUI

/// Chooses a repository and two of its revisions to compare as folders.
struct RevisionPickerSheet: View {
    let compare: (GitRepository, GitRevision, GitRevision) -> Void

    @AppStorage(DiffPreferences.lastRepositoryKey) private var lastRepository = ""
    @Environment(\.dismiss) private var dismiss
    @State private var refs: RepositoryRefs?
    @State private var old = GitRevision.commit("HEAD")
    @State private var new = GitRevision.workingTree
    @State private var error: String?
    @State private var isChoosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Compare Revisions").font(.title2.weight(.semibold))
            Form {
                LabeledContent("Repository") {
                    HStack {
                        Text(refs?.repository.root.path(percentEncoded: false) ?? String(localized: "None chosen"))
                            .foregroundStyle(refs == nil ? .secondary : .primary)
                            .lineLimit(1)
                            .truncationMode(.head)
                        Button("Choose…") { isChoosing = true }
                    }
                }
                if let refs {
                    RevisionMenu(title: String(localized: "Left"), refs: refs, selection: $old)
                    RevisionMenu(title: String(localized: "Right"), refs: refs, selection: $new)
                }
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }
            HStack {
                Button("Swap", systemImage: "arrow.left.arrow.right") { swap(&old, &new) }
                    .disabled(refs == nil)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Compare") {
                    guard let refs else { return }
                    dismiss()
                    compare(refs.repository, old, new)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(refs == nil || old == new)
            }
        }
        .padding(20)
        .frame(width: 520)
        .fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
            if case let .success(url) = result { Task { await open(url) } }
        }
        .task {
            if !lastRepository.isEmpty { await open(URL(filePath: lastRepository)) }
        }
    }

    private func open(_ url: URL) async {
        do {
            let loaded = try await Task.detached { try RepositoryRefs(repository: GitRepository(containing: url)) }.value
            refs = loaded
            error = nil
            lastRepository = loaded.repository.root.path
        } catch {
            self.error = error.localizedDescription
        }
    }
}
