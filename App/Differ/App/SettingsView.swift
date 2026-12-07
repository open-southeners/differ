import DifferKit
import SwiftUI

/// App settings: the defaults every comparison starts with.
struct SettingsView: View {
    @AppStorage(DiffPreferences.layoutKey) private var layout = DiffLayout.split
    @AppStorage(DiffPreferences.wrapKey) private var wrapLines = true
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
                Toggle("Ignore whitespace", isOn: $ignoreWhitespace)
                Toggle("Ignore case", isOn: $ignoreCase)
                Picker("Context", selection: $contextLines) {
                    Text("3 lines").tag(3)
                    Text("10 lines").tag(10)
                    Text("Whole file").tag(DiffPreferences.wholeFile)
                }
            }
            FinderSettingsSection()
            Section("Images") {
                LabeledContent("Difference threshold") {
                    ThresholdSlider(threshold: $imageThreshold, showsTitle: false)
                }
                Toggle("Ignore compression noise", isOn: $ignoreImageNoise)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}
