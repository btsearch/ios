import SwiftUI

struct LengthCounter: View {
    let text: String
    let limit: Int

    var body: some View {
        let length = text.utf16.count
        Text(verbatim: "\(length)/\(limit)")
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("\(length) of \(limit) characters"))
    }
}
