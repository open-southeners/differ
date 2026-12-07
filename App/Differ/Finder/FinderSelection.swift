import AppKit

/// Reads what's selected in Finder, through Apple Events (needs the Automation permission for Finder).
@MainActor
enum FinderSelection {
    nonisolated static let bundleIdentifier = "com.apple.finder"

    private static let script: NSAppleScript? = {
        let script = NSAppleScript(source: """
        tell application "Finder"
            set picked to selection as alias list
            set paths to {}
            repeat with anItem in picked
                set end of paths to POSIX path of anItem
            end repeat
            return paths
        end tell
        """)
        script?.compileAndReturnError(nil)
        return script
    }()

    /// The selected items' file URLs, in selection order; empty when nothing is selected or access is denied.
    static func selectedURLs() -> [URL] {
        var error: NSDictionary?
        guard let result = script?.executeAndReturnError(&error), result.numberOfItems > 0 else { return [] }
        return (1 ... result.numberOfItems).compactMap { index in
            result.atIndex(index)?.stringValue.map { URL(filePath: $0) }
        }
    }

    /// Whether Finder is the app in front and the user isn't typing in it (renaming a file, searching).
    static func isFrontAndNotEditing() -> Bool {
        guard let finder = NSWorkspace.shared.frontmostApplication,
              finder.bundleIdentifier == bundleIdentifier else { return false }
        let app = AXUIElementCreateApplication(finder.processIdentifier)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return true }
        var role: CFTypeRef?
        AXUIElementCopyAttributeValue(focused as! AXUIElement, kAXRoleAttribute as CFString, &role)
        let textRoles: Set<String> = [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, "AXSearchField"]
        return !textRoles.contains(role as? String ?? "")
    }
}
