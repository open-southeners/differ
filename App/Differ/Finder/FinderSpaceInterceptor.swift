import AppKit
import CoreGraphics

/// Turns Space in Finder into a Differ comparison when exactly two items are selected; with any other
/// selection, Space reaches Finder and Quick Look as usual.
///
/// Quick Look extensions only ever receive one file, so this watches the keyboard instead. It needs the
/// Accessibility permission (to see and hold back the key press) and Automation for Finder (to read the selection).
@MainActor
final class FinderSpaceInterceptor {
    static let shared = FinderSpaceInterceptor()

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    /// Starts watching if allowed to; returns whether it's running.
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        guard AXIsProcessTrusted() else { return false }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                FinderSpaceInterceptor.handle(type: type, event: event)
            },
            userInfo: nil
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        self.tap = nil
        source = nil
    }

    /// Runs on the main run loop, where the tap is installed.
    nonisolated private static func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // The tap is on the main run loop, so this runs on the main thread.
        nonisolated(unsafe) let event = event
        let swallow: Bool = MainActor.assumeIsolated {
            switch type {
            case .tapDisabledByTimeout, .tapDisabledByUserInput:
                // macOS switches a slow tap off; switch it back on.
                if let tap = shared.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                return false
            case .keyDown:
                return shared.shouldCompare(event)
            default:
                return false
            }
        }
        return swallow ? nil : Unmanaged.passUnretained(event)
    }

    /// Whether this key press is Space in Finder with two items selected; if so, opens the comparison.
    private func shouldCompare(_ event: CGEvent) -> Bool {
        let space: Int64 = 49
        guard event.getIntegerValueField(.keyboardEventKeycode) == space,
              event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return false }
        let modifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
        guard event.flags.intersection(modifiers).isEmpty,
              FinderSelection.isFrontAndNotEditing() else { return false }
        let selected = FinderSelection.selectedURLs()
        guard selected.count == 2 else { return false }

        let finder = NSWorkspace.shared.frontmostApplication
        DispatchQueue.main.async {
            QuickComparePanel.show(.compareOlderFirst(selected[0], selected[1]), returningTo: finder)
        }
        return true
    }
}
