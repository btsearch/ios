import Foundation

enum Rat: String, CaseIterable, Hashable, Sendable, Codable, CodingKeyRepresentable, OpenEnum {
    case nr, lte, umts, gsm, cdma, iot, other

    static let known: [Rat] = [.nr, .lte, .umts, .gsm]

    var generation: String? {
        switch self {
        case .nr: "5G"
        case .lte: "4G"
        case .umts: "3G"
        case .gsm: "2G"
        case .iot: "NB"
        case .cdma, .other: nil
        }
    }

    var name: String {
        switch self {
        case .nr: "NR"
        case .lte: "LTE"
        case .umts: "UMTS"
        case .gsm: "GSM"
        case .cdma: "CDMA"
        case .iot: "IoT"
        case .other: String(localized: "Other")
        }
    }

    var title: String { [generation, name].compactMap { $0 }.joined(separator: " ") }

    var sortOrder: Int {
        switch self {
        case .nr: 0
        case .lte: 1
        case .umts: 2
        case .cdma: 3
        case .gsm: 4
        case .iot: 5
        case .other: 6
        }
    }
}

enum CellType: String, CaseIterable, Hashable, Sendable, Codable, OpenEnum {
    case macro, micro, pico, femto, other

    static let known: [CellType] = [.macro, .micro, .pico, .femto]

    var title: String {
        switch self {
        case .macro: String(localized: "Macro")
        case .micro: String(localized: "Micro")
        case .pico: String(localized: "Pico")
        case .femto: String(localized: "Femto")
        case .other: String(localized: "Other")
        }
    }
}

enum NRMode: String, CaseIterable, Hashable, Sendable, Codable, OpenEnum {
    case sa, nsa, other

    static let filterable: [NRMode] = [.sa, .nsa]

    var title: String {
        switch self {
        case .sa: "SA"
        case .nsa: "NSA"
        case .other: "NR"
        }
    }
}
