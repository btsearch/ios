import Foundation

struct Structure: Decodable, Hashable, Sendable {
    let type: StructureType?
    let owner: StructureOwner?
    let note: String?
}

struct StructureType: RawRepresentable, Hashable, Sendable, Codable {
    private struct Known: Sendable {
        let rawValue: String
        let title: LocalizedStringResource
        let systemImage: String
    }

    private static let known: [Known] = [
        Known(rawValue: "latticeTower", title: "Lattice tower", systemImage: "antenna.radiowaves.left.and.right"),
        Known(rawValue: "tubularTower", title: "Tubular tower", systemImage: "capsule.portrait"),
        Known(rawValue: "concreteTower", title: "Concrete tower", systemImage: "mappin"),
        Known(rawValue: "tower", title: "Tower", systemImage: "light.beacon.max"),
        Known(rawValue: "mast", title: "Mast", systemImage: "dot.radiowaves.up.forward"),
        Known(rawValue: "rooftopMast", title: "Rooftop mast", systemImage: "dot.radiowaves.left.and.right"),
        Known(rawValue: "rooftop", title: "Rooftop", systemImage: "house"),
        Known(rawValue: "buildingTower", title: "Building tower", systemImage: "building"),
        Known(rawValue: "facade", title: "Facade", systemImage: "building.2"),
        Known(rawValue: "chimney", title: "Chimney", systemImage: "smoke"),
        Known(rawValue: "church", title: "Church", systemImage: "building.columns"),
        Known(rawValue: "waterTower", title: "Water tower", systemImage: "drop"),
        Known(rawValue: "floodlightTower", title: "Floodlight tower", systemImage: "lightbulb"),
        Known(rawValue: "silo", title: "Silo", systemImage: "cylinder"),
        Known(rawValue: "pole", title: "Pole", systemImage: "bolt"),
        Known(rawValue: "advertisingPylon", title: "Advertising pylon", systemImage: "megaphone"),
        Known(rawValue: "relocatableMast", title: "Relocatable mast", systemImage: "wifi.router"),
        Known(rawValue: "mobileMast", title: "Mobile mast", systemImage: "truck.box"),
        Known(rawValue: "tunnel", title: "Tunnel", systemImage: "tram.tunnel.fill"),
        Known(rawValue: "indoor", title: "Indoor", systemImage: "door.left.hand.closed")
    ]

    private static let knownByRawValue = Dictionary(uniqueKeysWithValues: known.map { ($0.rawValue, $0) })

    static let all: [StructureType] = known.map { StructureType(rawValue: $0.rawValue) }

    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }

    var title: String {
        Self.knownByRawValue[rawValue].map { String(localized: $0.title) } ?? String(localized: "Other structure")
    }

    var systemImage: String {
        Self.knownByRawValue[rawValue]?.systemImage ?? "antenna.radiowaves.left.and.right"
    }
}

struct StructureOwner: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let countryCode: String?
    let name: String
    let brandId: Int?
    let operatorId: Int?

    static func proposedTitle(_ name: String) -> String {
        String(localized: "\(name) (new)")
    }
}
