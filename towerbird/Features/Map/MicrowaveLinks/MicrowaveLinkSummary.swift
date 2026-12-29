import SwiftUI

enum MicrowaveLinkSummary {
    static func line(for group: MicrowaveLinkGroup, units: UnitSystem) -> AttributedString {
        let length = AttributedString(Formatting.preciseDistance(group.length, units: units))
        var kind: AttributedString?
        if group.kind != .unknown {
            kind = AttributedString(group.kind.rawValue)
            kind?.foregroundColor = kindColor(group.kind)
            kind?.font = Font.subheadline.weight(.semibold)
        }
        return .gapJoined([length, kind, speeds(group)])
    }

    static let speedColor = Color.dynamic(light: 0x059669, dark: 0x34D399)

    static func kindColor(_ kind: MicrowaveLinkGroup.Kind) -> Color {
        switch kind {
        case .fdd, .fdd2: .blue
        case .xpic, .xpic2: .orange
        case .sd, .unknown: .secondary
        }
    }

    static func speeds(_ group: MicrowaveLinkGroup) -> AttributedString? {
        let (dl, ul) = group.speeds
        let down = dl.map(LinkFormat.speed)
        let up = ul.map(LinkFormat.speed)
        func part(_ arrow: String, _ speed: String) -> AttributedString {
            var value = AttributedString(speed)
            value.foregroundColor = speedColor
            return AttributedString(arrow + " ") + value
        }
        if let down, down == up { return part("⇅", down) }
        let parts = [down.map { part("↓", $0) }, up.map { part("↑", $0) }].compactMap { $0 }
        guard var result = parts.first else { return nil }
        for next in parts.dropFirst() { result += AttributedString(" ") + next }
        return result
    }
}
