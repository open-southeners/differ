import Foundation

/// Files that are written to disk only when something first reads them, such as a file at a git revision,
/// which would be slow to copy out ahead of time for a whole repository.
public final class LazyFiles: @unchecked Sendable {
    public static let shared = LazyFiles()

    private let lock = NSLock()
    private var loaders: [String: @Sendable () throws -> Data] = [:]

    /// Registers how to produce the file at `url`; nothing is written yet.
    public func register(_ url: URL, loader: @escaping @Sendable () throws -> Data) {
        lock.withLock { loaders[url.path] = loader }
    }

    /// Writes the file at `url` if it's registered and not written yet. Call before reading.
    public func materialize(_ url: URL) throws {
        guard let loader = lock.withLock({ loaders.removeValue(forKey: url.path) }) else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try loader().write(to: url, options: .atomic)
        } catch {
            // Let a later read try again.
            lock.withLock { loaders[url.path] = loader }
            throw error
        }
    }
}
