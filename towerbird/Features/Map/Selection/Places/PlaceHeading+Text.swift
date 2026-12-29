import SwiftUI

extension PlaceHeading {
    @MainActor
    func titleText(font: Font, regionFont: Font) -> Text {
        guard let region else { return Text(verbatim: title).font(font) }
        let name = Text(verbatim: title + ",")
            .font(font)
        let suffix = Text(verbatim: region.replacingOccurrences(of: " ", with: "\u{00A0}"))
            .font(regionFont)
            .foregroundStyle(.secondary)
        return Text("\(name) \(suffix)")
    }
}
