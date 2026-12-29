import Foundation

struct OperatorBrand: Hashable, Sendable, Identifiable {
    enum Rank: Hashable, Comparable, Sendable {
        case operatorPriority(Int)
        case brandOnly
        case other
    }

    let id: String
    let displayName: String
    let hex: UInt32
    let logo: UploadLink?
    let rank: Rank

    var isOther: Bool { id == Self.other.id }
    var logoURL: URL? { logo?.url }

    init(_ info: Operator, brand: Brand?) {
        let rank = Rank.operatorPriority(info.sortPriority ?? (100 + info.id))
        if let brand {
            self.init(brand: brand, rank: rank)
        } else {
            self.init(id: "operator-\(info.id)", displayName: info.name, hex: Self.neutralHex, logo: nil, rank: rank)
        }
    }

    init(brand: Brand) {
        self.init(brand: brand, rank: .brandOnly)
    }

    private init(brand: Brand, rank: Rank) {
        self.init(id: "brand-\(brand.id)", displayName: brand.name, hex: brand.color.flatMap(Self.hex(from:)) ?? Self.neutralHex, logo: brand.logo?.url, rank: rank)
    }

    private init(id: String, displayName: String, hex: UInt32, logo: UploadLink?, rank: Rank) {
        self.id = id
        self.displayName = displayName
        self.hex = hex
        self.logo = logo
        self.rank = rank
    }

    static let other = OperatorBrand(id: "other", displayName: String(localized: "Other"), hex: neutralHex, logo: nil, rank: .other)

    private static let neutralHex: UInt32 = 0x8E8E93

    private static func hex(from string: String) -> UInt32? {
        let digits = string.hasPrefix("#") ? String(string.dropFirst()) : string
        guard digits.count == 6 else { return nil }
        return UInt32(digits, radix: 16)
    }
}

extension Sequence<OperatorBrand> {
    var drawingOrder: [OperatorBrand] {
        Set(self).sorted { ($0.rank, $0.id) < ($1.rank, $1.id) }
    }
}
