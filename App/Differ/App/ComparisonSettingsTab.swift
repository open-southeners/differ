import DifferKit
import SwiftUI

/// Settings › Comparison: the defaults every text and image comparison starts with.
struct ComparisonSettingsTab: View {
    @AppStorage(DiffPreferences.layoutKey) private var layout = DiffLayout.split
    @AppStorage(DiffPreferences.wrapKey) private var wrapLines = true
    @AppStorage(DiffPreferences.syntaxHighlightingKey) private var syntaxHighlighting = true
    @AppStorage(DiffPreferences.ignoreWhitespaceKey) private var ignoreWhitespace = false
    @AppStorage(DiffPreferences.ignoreCaseKey) private var ignoreCase = false
    @AppStorage(DiffPreferences.contextLinesKey) private var contextLines = 3
    @AppStorage(DiffPreferences.imageThresholdKey) private var imageThreshold = ImageDiffOptions.defaultThreshold
    @AppStorage(DiffPreferences.imageIgnoreNoiseKey) private var ignoreImageNoise = true

    var body: some View {
        Form {
            Section("Text") {
                Picker("Layout", selection: $layout) {
                    ForEach(DiffLayout.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Wrap long lines", isOn: $wrapLines)
                Toggle("Syntax highlighting", isOn: $syntaxHighlighting)
                Toggle("Ignore whitespace", isOn: $ignoreWhitespace)
                Toggle("Ignore case", isOn: $ignoreCase)
                Picker("Context", selection: $contextLines) {
                    Text("3 lines").tag(3)
                    Text("10 lines").tag(10)
                    Text("Whole file").tag(DiffPreferences.wholeFile)
                }
            }
            Section("Images") {
                LabeledContent("Difference threshold") {
                    ThresholdSlider(threshold: $imageThreshold, showsTitle: false)
                }
                Toggle("Ignore compression noise", isOn: $ignoreImageNoise)
            }
        }
    }
}
