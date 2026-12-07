import DifferKit
import SwiftUI

/// The two revisions of a repository comparison, as menus in the toolbar; choosing one compares again.
struct RevisionToolbarPickers: View {
    let session: ComparisonSession
    let repository: GitRepository

    @State private var refs: RepositoryRefs?
    @State private var old: GitRevision
    @State private var new: GitRevision

    init(session: ComparisonSession, repository: GitRepository, old: GitRevision, new: GitRevision) {
        self.session = session
        self.repository = repository
        _old = State(initialValue: old)
        _new = State(initialValue: new)
    }

    var body: some View {
        HStack(spacing: 6) {
            if let refs {
                picker(String(localized: "Left Revision"), refs: refs, selection: $old)
                Image(systemName: "arrow.left.arrow.right")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                picker(String(localized: "Right Revision"), refs: refs, selection: $new)
            }
        }
        .task(id: repository) {
            let repository = repository
            refs = try? await Task.detached { try RepositoryRefs(repository: repository) }.value
        }
        .onChange(of: old) { compare() }
        .onChange(of: new) { compare() }
    }

    /// A menu button labelled with just the revision's name; the full list, commit subjects and all, opens from it.
    private func picker(_ title: String, refs: RepositoryRefs, selection: Binding<GitRevision>) -> some View {
        Menu {
            RevisionMenu(title: title, refs: refs, selection: selection)
                .pickerStyle(.inline)
        } label: {
            Label(selection.wrappedValue.title, systemImage: selection.wrappedValue == .workingTree ? "folder" : "arrow.triangle.branch")
                .labelStyle(.titleAndIcon)
        }
        .menuIndicator(.visible)
        .fixedSize()
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(selection.wrappedValue.title)
    }

    private func compare() {
        guard old != new else { return }
        Task { await session.compare(.revision(repository, old), .revision(repository, new)) }
    }
}
