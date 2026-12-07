import DifferKit
import SwiftUI

/// Picks a revision: the working tree, staged files, or a branch, tag or recent commit.
struct RevisionMenu: View {
    let title: String
    let refs: RepositoryRefs
    @Binding var selection: GitRevision

    var body: some View {
        Picker(title, selection: $selection) {
            Text("Working Tree (uncommitted changes)").tag(GitRevision.workingTree)
            Text("Staged").tag(GitRevision.staged)
            Text(refs.currentBranch.map { String(localized: "HEAD (\($0))") } ?? "HEAD").tag(GitRevision.commit("HEAD"))
            if let other = unlistedSelection {
                Text(verbatim: other).tag(selection)
            }
            section("Branches", refs.branches)
            section("Remote Branches", refs.remoteBranches)
            section("Tags", refs.tags)
            Section("Recent Commits") {
                ForEach(refs.commits) { commit in
                    Text(verbatim: "\(commit.shortHash)  \(commit.subject)").tag(GitRevision.commit(commit.name))
                }
            }
        }
    }

    /// A revision chosen elsewhere (such as `git difftool`'s) that none of the lists hold, so the menu can still show it.
    private var unlistedSelection: String? {
        guard case let .commit(name) = selection, name != "HEAD" else { return nil }
        let listed = (refs.branches + refs.remoteBranches + refs.tags + refs.commits).contains { $0.name == name }
        return listed ? nil : name
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, _ items: [GitRef]) -> some View {
        if !items.isEmpty {
            Section(title) {
                ForEach(items) { ref in
                    Text(verbatim: ref.name).tag(GitRevision.commit(ref.name))
                }
            }
        }
    }
}
