import DifferKit

/// What a repository offers to compare: its branches, tags and recent commits.
struct RepositoryRefs: Sendable {
    var repository: GitRepository
    var currentBranch: String?
    var branches: [GitRef] = []
    var remoteBranches: [GitRef] = []
    var tags: [GitRef] = []
    var commits: [GitRef] = []

    init(repository: GitRepository) throws {
        self.repository = repository
        currentBranch = repository.currentBranch()
        let refs = try repository.refs()
        branches = refs.filter { $0.kind == .branch }
        remoteBranches = refs.filter { $0.kind == .remoteBranch }
        tags = refs.filter { $0.kind == .tag }
        commits = try repository.recentCommits(limit: 30)
    }

    /// The branch a feature branch usually merges into, if the repository has one.
    var mainBranch: String? {
        ["main", "master", "trunk", "develop"].first { name in branches.contains { $0.name == name } }
    }
}
