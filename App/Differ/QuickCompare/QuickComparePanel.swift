import AppKit
import SwiftUI

/// A floating, Quick Look–style panel showing one comparison. Space or Esc closes it.
final class QuickComparePanel: NSPanel {
    /// Open panels, kept alive until they close.
    private static var open: [QuickComparePanel] = []

    /// The app to bring back to the front when the panel closes (Finder, when opened with Space there).
    private var returnTo: NSRunningApplication?

    static func show(_ request: LaunchRequest, returningTo app: NSRunningApplication? = nil) {
        let panel = QuickComparePanel(request: request)
        panel.returnTo = app
        open.append(panel)
        if open.count > 1, let previous = open.dropLast().last {
            // Cascade from the last one instead of stacking exactly on top.
            panel.setFrameTopLeftPoint(NSPoint(x: previous.frame.minX + 28, y: previous.frame.maxY - 28))
        } else {
            panel.center()
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    private init(request: LaunchRequest) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        title = request.title
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        minSize = NSSize(width: 600, height: 360)
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        // Quick Look has no red, yellow and green buttons; the panel's own bar has a close button instead.
        for kind: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(kind)?.isHidden = true
        }
        contentView = NSHostingView(rootView: QuickCompareView(request: request) { [weak self] in self?.close() })
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Esc.
    override func cancelOperation(_ sender: Any?) {
        close()
    }

    /// Space closes the panel, as in Quick Look, unless a text field is being edited.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 49,
           event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
           !((firstResponder as? NSTextView)?.isEditable ?? false) {
            close()
            return
        }
        super.sendEvent(event)
    }

    override func close() {
        super.close()
        Self.open.removeAll { $0 === self }
        // Like Quick Look: closing hands the keyboard back to Finder, with the same selection.
        if Self.open.isEmpty, let returnTo, !returnTo.isTerminated {
            returnTo.activate()
        }
    }
}
