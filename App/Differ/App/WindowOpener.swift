import AppKit
import SwiftUI

/// Opens a comparison window from AppKit code, which has no `openWindow` action of its own: a tiny invisible
/// window hosts a SwiftUI view that calls it, then closes.
@MainActor
enum WindowOpener {
    private static var helpers: Set<NSWindow> = []

    static func open(_ request: LaunchRequest) {
        let helper = NSWindow(
            contentRect: CGRect(x: -10_000, y: -10_000, width: 1, height: 1),
            styleMask: .borderless, backing: .buffered, defer: false
        )
        helper.isReleasedWhenClosed = false
        helper.alphaValue = 0
        helper.ignoresMouseEvents = true
        helpers.insert(helper)
        helper.contentView = NSHostingView(rootView: OpenWindowTrigger(request: request) {
            helper.close()
            helpers.remove(helper)
        })
        helper.orderFrontRegardless()
        NSApp.activate()
    }
}

private struct OpenWindowTrigger: View {
    let request: LaunchRequest
    let done: () -> Void

    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Color.clear.onAppear {
            openWindow(value: request)
            done()
        }
    }
}
