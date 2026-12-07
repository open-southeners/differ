import AppKit
import UniformTypeIdentifiers

/// The "Compare in Differ" Finder Quick Action: takes the selected files or folders and opens
/// Differ's quick-compare panel for them, older file on the left.
final class ActionRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let providers = (context.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
            .filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }

        let collected = CollectedURLs(count: providers.count)
        let group = DispatchGroup()
        for (index, provider) in providers.enumerated() {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var url = item as? URL
                if url == nil, let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                }
                collected.set(url, at: index)
                group.leave()
            }
        }

        nonisolated(unsafe) let context = context
        group.notify(queue: .main) {
            let selected = collected.urls
            if selected.count >= 2, let link = Self.compareLink(for: selected) {
                NSWorkspace.shared.open(link)
            }
            context.completeRequest(returningItems: nil)
        }
    }

    /// `differ://compare?left=…&right=…` for the first two items: the older one on the left.
    static func compareLink(for urls: [URL]) -> URL? {
        let pair = Array(urls.prefix(2)).sorted { modified($0) < modified($1) }
        var components = URLComponents()
        components.scheme = "differ"
        components.host = "compare"
        components.queryItems = [
            URLQueryItem(name: "left", value: pair[0].path(percentEncoded: false)),
            URLQueryItem(name: "right", value: pair[1].path(percentEncoded: false)),
        ]
        return components.url
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

/// File URLs arriving from item providers on arbitrary queues.
private final class CollectedURLs: @unchecked Sendable {
    private let lock = NSLock()
    private var slots: [URL?]

    init(count: Int) { slots = Array(repeating: nil, count: count) }

    func set(_ url: URL?, at index: Int) {
        lock.withLock { slots[index] = url }
    }

    /// The URLs in selection order, skipping any that couldn't be read.
    var urls: [URL] { lock.withLock { slots.compactMap { $0 } } }
}
