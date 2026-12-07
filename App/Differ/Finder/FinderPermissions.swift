import AppKit
import ApplicationServices
import CoreServices

/// The two permissions Space-to-compare in Finder needs.
enum FinderPermissions {
    /// Accessibility: lets Differ see and hold back the Space key press.
    @MainActor
    static var accessibilityGranted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt that points to Privacy & Security → Accessibility.
    @MainActor
    static func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    enum AutomationState {
        case granted, denied, notAsked, finderNotRunning
    }

    /// Automation for Finder: lets Differ read which files are selected. Blocks while the system asks, so call it off the main actor.
    static func automationState(ask: Bool) -> AutomationState {
        let target = NSAppleEventDescriptor(bundleIdentifier: FinderSelection.bundleIdentifier)
        let status = AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
        switch status {
        case noErr: return .granted
        case OSStatus(errAEEventNotPermitted): return .denied
        case OSStatus(procNotFound): return .finderNotRunning
        default: return .notAsked
        }
    }

    @MainActor
    static func openPrivacySettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
