import CoreLocation
import MapKit

struct MicrowaveLinkGroup: Identifiable, Sendable {
    enum Kind: String, Sendable {
        case fdd = "FDD"
        case fdd2 = "2+0 FDD"
        case xpic = "XPIC"
        case xpic2 = "2+0 XPIC"
        case sd = "SD"
        case unknown = "UNKNOWN"

        var countsOtherDirections: Bool {
            switch self {
            case .fdd, .fdd2, .xpic, .sd: true
            case .xpic2, .unknown: false
            }
        }
    }

    private enum GroupKey: Hashable {
        case permit(licenseeID: Int?, number: String)
        case ends(licenseeID: Int?, String, String)
    }

    private struct DirectionKey: Hashable {
        let tx: String
        let rx: String
    }

    let id: Int
    let a: CLLocationCoordinate2D
    let b: CLLocationCoordinate2D
    let licensee: Licensee?
    let brand: OperatorBrand?
    let directions: [MicrowaveLink]
    let kind: Kind
    let isExpired: Bool

    static let fallbackColor = UIColor(hex: 0x3B82F6)

    private static let payloadShare = 0.85
    private static let maxModulationBits: Double = 14

    var color: UIColor { brand?.uiColor ?? Self.fallbackColor }
    var length: Double { Geodesy.distance(a, b) }
    var permitNumber: String? { directions.first?.permit.number }
    var licenseeName: String { licensee.displayName }

    func contains(linkID id: Int) -> Bool {
        directions.contains { $0.id == id }
    }

    func drawsLike(_ other: MicrowaveLinkGroup) -> Bool {
        id == other.id && brand == other.brand && licensee == other.licensee && kind == other.kind && isExpired == other.isExpired
            && a.isSame(as: other.a) && b.isSame(as: other.b)
            && directions.map(\.id) == other.directions.map(\.id)
            && directions.map(\.updatedAt) == other.directions.map(\.updatedAt)
    }

    func isForward(_ direction: MicrowaveLink) -> Bool {
        direction.tx.coordinate.isSame(as: a)
    }

    func label(for direction: MicrowaveLink) -> String {
        isForward(direction) ? "A→B" : "B→A"
    }

    // Rates add up, but with space diversity only the best counts
    var speeds: (dl: Double?, ul: Double?) {
        var dl: Double?
        var ul: Double?
        for direction in directions {
            guard let speed = Self.speed(of: direction) else { continue }
            if isForward(direction) {
                dl = combined(dl, speed)
            } else {
                ul = combined(ul, speed)
            }
        }
        return (dl, ul)
    }

    private func combined(_ total: Double?, _ speed: Double) -> Double {
        guard let total else { return speed }
        return kind == .sd ? max(total, speed) : total + speed
    }

    static func groups(from links: [MicrowaveLink], today: Date = Calendar.current.startOfDay(for: .now), brand: (Licensee?) -> OperatorBrand?) -> [MicrowaveLinkGroup] {
        let todayText = APIDate.dayString(today)
        return links.groupedInOrder(by: groupKey).map { group in
            let entries = group.elements
            let first = entries[0]
            let kind = classify(entries)
            let (a, b) = first.tx.coordinate.exactKey <= first.rx.coordinate.exactKey
                ? (first.tx.coordinate, first.rx.coordinate)
                : (first.rx.coordinate, first.tx.coordinate)
            let aKey = a.exactKey
            let byChannel: (MicrowaveLink, MicrowaveLink) -> Bool = { channelKey($0).localizedCompare(channelKey($1)) == .orderedAscending }
            let forward = entries.filter { $0.tx.coordinate.exactKey == aKey }.sorted(by: byChannel)
            let reverse = entries.filter { $0.tx.coordinate.exactKey != aKey }.sorted(by: byChannel)
            let directions = kind == .xpic ? forward + reverse : interleave(forward, reverse)
            let isExpired = directions.contains { APIDate.isDay($0.permit.expiresOn, before: todayText) }
            return MicrowaveLinkGroup(id: first.id, a: a, b: b, licensee: first.licensee, brand: brand(first.licensee), directions: directions, kind: kind, isExpired: isExpired)
        }
    }

    private static func groupKey(_ link: MicrowaveLink) -> GroupKey {
        if let number = link.permit.number, !number.isEmpty {
            return .permit(licenseeID: link.licenseeId, number: number)
        }
        let tx = link.tx.coordinate.exactKey
        let rx = link.rx.coordinate.exactKey
        return tx < rx ? .ends(licenseeID: link.licenseeId, tx, rx) : .ends(licenseeID: link.licenseeId, rx, tx)
    }

    static func classify(_ entries: [MicrowaveLink]) -> Kind {
        let directions = entries.groupedInOrder { DirectionKey(tx: $0.tx.coordinate.exactKey, rx: $0.rx.coordinate.exactKey) }
        var busiest: [MicrowaveLink] = []
        for direction in directions where direction.elements.count > busiest.count {
            busiest = direction.elements
        }
        if busiest.count == 1 { return .fdd }

        let frequencies = busiest.groupedInOrder(by: \.frequencyMhz).map { $0.elements.map(\.polarization) }
        if frequencies.count == 1 { return Set(frequencies[0]).count > 1 ? .xpic : .sd }
        if frequencies.allSatisfy({ $0.count == 1 }) { return .fdd2 }
        if frequencies.count == 2, frequencies.allSatisfy({ $0.count == 2 && Set($0).count == 2 }) { return .xpic2 }
        return .unknown
    }

    private static func interleave(_ a: [MicrowaveLink], _ b: [MicrowaveLink]) -> [MicrowaveLink] {
        var result: [MicrowaveLink] = []
        for index in 0..<max(a.count, b.count) {
            if index < a.count { result.append(a[index]) }
            if index < b.count { result.append(b[index]) }
        }
        return result
    }

    private static func channelKey(_ link: MicrowaveLink) -> String {
        "\(link.polarization ?? ""):\(link.frequencyMhz.exactText)"
    }

    private static let bitsByModulation: [String: Int] = [
        "BPSK": 1, "QPSK": 2, "4QAM": 2, "8QAM": 3, "16QAM": 4, "32QAM": 5, "64QAM": 6, "128QAM": 7,
        "256QAM": 8, "512QAM": 9, "1024QAM": 10, "2048QAM": 11, "4096QAM": 12
    ]

    static func modulationBits(_ modulation: String) -> Int? {
        let normalized = modulation.uppercased().filter { !$0.isWhitespace && $0 != "-" && $0 != "_" }
        if let bits = bitsByModulation[normalized] { return bits }
        if normalized.contains("QPSK") { return 2 }
        if normalized.contains("BPSK") { return 1 }
        guard let match = normalized.firstMatch(of: #/(\d+)QAM/#), let points = Double(match.1) else { return nil }
        let bits = log2(points)
        guard bits == bits.rounded(), bits >= 1, bits <= maxModulationBits else { return nil }
        return Int(bits)
    }

    static func speed(of direction: MicrowaveLink) -> Double? {
        guard let width = direction.channelWidthMhz, width != 0, let modulation = direction.modulation,
              let bits = modulationBits(modulation) else { return nil }
        return width * Double(bits) * payloadShare
    }
}

extension Array where Element == MicrowaveLinkGroup {
    func containing(linkIDs ids: [Int]) -> [MicrowaveLinkGroup] {
        ids.compactMap { id in first { $0.contains(linkID: id) } }
    }

    func drawsLike(_ other: [MicrowaveLinkGroup]) -> Bool {
        count == other.count && zip(self, other).allSatisfy { $0.drawsLike($1) }
    }
}
