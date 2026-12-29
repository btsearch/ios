import UIKit

enum MarkerImage: Hashable {
    case pie(colors: [UInt32], ring: MarkerRing)
    case frame(colors: [UInt32], look: PlannedEMFFrameLook, isDark: Bool)
    case dot(colors: [UInt32], ring: MarkerRing, isSelected: Bool)
    case estimatedRing(colors: [UInt32], isDashed: Bool)

    var isRing: Bool {
        guard case .estimatedRing = self else { return false }
        return true
    }

    var name: String {
        switch self {
        case let .pie(colors, ring):
            "bts-pie-" + Self.hexes(colors) + "_" + ring.rawValue
        case let .frame(colors, look, isDark):
            "bts-emf-" + Self.hexes(colors) + "_" + look.rawValue + "_" + (isDark ? "d" : "l")
        case let .dot(colors, ring, isSelected):
            "bts-dot-" + Self.hexes(colors) + "_" + ring.rawValue + (isSelected ? "_s" : "")
        case let .estimatedRing(colors, isDashed):
            "bts-estimated-ring-" + Self.hexes(colors) + (isDashed ? "_d" : "_s")
        }
    }

    private static func hexes(_ colors: [UInt32]) -> String {
        colors.map { UIColor.cssHex($0) }.joined(separator: "-")
    }
}

enum PlannedEMFFrameLook: String, Hashable {
    case regular, onChosenLocation, selected

    var side: CGFloat {
        switch self {
        case .regular: 30
        case .onChosenLocation: 42
        case .selected: 34
        }
    }

    var line: CGFloat {
        switch self {
        case .regular, .onChosenLocation: 2.5
        case .selected: 3.3
        }
    }

    var halo: CGFloat {
        switch self {
        case .regular, .onChosenLocation: 4.7
        case .selected: 5.5
        }
    }
}

extension Sequence<OperatorBrand> {
    var markerColors: [UInt32] {
        let colors = drawingOrder.map(\.hex)
        return colors.isEmpty ? [OperatorBrand.other.hex] : colors
    }
}
