import SwiftUI

/// Sets Differ up for the shell, `git difftool` and Tower.
struct GitSettingsSection: View {
    @State private var link: URL?
    @State private var difftool = false
    @State private var mergetool = false
    @State private var tower = false
    @State private var error: String?

    var body: some View {
        Section {
            LabeledContent {
                if let link {
                    Label("Installed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        .help(link.path)
                } else if GitIntegration.writableLinkFolder != nil {
                    Button("Install") { run { link = try GitIntegration.installLink() } }
                } else {
                    Button("Copy Command") { copyInstallCommand() }
                        .help(GitIntegration.installCommand)
                }
            } label: {
                Text("Command-line tool")
                Text(link == nil && GitIntegration.writableLinkFolder == nil
                     ? "Run the copied command in Terminal to add `differ`, which compares files and folders from the shell."
                     : "Adds `differ`, which compares files and folders from the shell: `differ old.txt new.txt`.")
            }
        } header: {
            Text("Command Line")
        }
        Section {
            LabeledContent {
                if difftool {
                    Label("Set Up", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button("Set Up") { run { try GitIntegration.configureDifftool() } }
                }
            } label: {
                Text("git difftool")
                Text("Makes Differ git's diff tool. `git difftool -d main feature` compares two branches folder by folder.")
            }
            LabeledContent {
                if mergetool {
                    Label("Set Up", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button("Set Up") { run { try GitIntegration.configureMergetool() } }
                }
            } label: {
                Text("git mergetool")
                Text("Resolves merge conflicts in Differ: `git mergetool` opens each conflicted file, and saving marks it resolved.")
            }
            if GitIntegration.isTowerInstalled {
                LabeledContent {
                    if tower {
                        Label("Added", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Add to Tower") { run { try GitIntegration.configureTower() } }
                    }
                } label: {
                    Text("Tower")
                    Text("Then choose Differ as the diff and merge tool in Tower's settings, under Integration (restart Tower if it isn't listed). Use “Perform Directory Diff” to compare whole commits and branches.")
                }
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }
        } header: {
            Text("Diff Tool")
        }
        .task { await refresh() }
    }

    private func run(_ action: @escaping () throws -> Void) {
        do {
            try action()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        Task { await refresh() }
    }

    private func refresh() async {
        link = GitIntegration.installedLink
        tower = GitIntegration.isTowerConfigured
        difftool = await Task.detached { GitIntegration.isDifftoolConfigured }.value
        mergetool = await Task.detached { GitIntegration.isMergetoolConfigured }.value
    }

    private func copyInstallCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(GitIntegration.installCommand, forType: .string)
    }
}
