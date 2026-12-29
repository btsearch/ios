import SwiftUI

struct GapText: View {
    private let text: Text
    private let spokenText: String

    init(_ line: String) {
        text = Text(verbatim: line)
        spokenText = line.spokenWithCommas
    }

    init(_ line: AttributedString) {
        text = Text(line)
        spokenText = line.spokenWithCommas
    }

    var body: some View {
        text.accessibilityLabel(spokenText)
    }
}
