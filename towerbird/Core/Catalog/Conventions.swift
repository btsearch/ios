import Foundation

struct CountryConventions: Decodable, Hashable, Sendable {
    struct SharedAreaCode: Decodable, Hashable, Sendable {
        let umts: Bool
        let lte: Bool
        let nr: Bool
    }

    let defaultGnbidLength: Int
    let sharedAreaCode: SharedAreaCode
    let identifierPrefixes: [String: String]
}

struct OperatorConventions: Decodable, Hashable, Sendable {
    struct LteSectorRule: Decodable, Hashable, Sendable {
        struct SequenceStart: Decodable, Hashable, Sendable {
            // A digit of the cell's ECI, not of its CLID
            let eciDigitPlace: Int?
            let values: [Int]

            private enum CodingKeys: String, CodingKey {
                case eciDigit, values
            }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                let digit = try container.decode(String.self, forKey: .eciDigit)
                eciDigitPlace = switch digit {
                case "ones": 1
                case "tens": 10
                default: nil
                }
                values = try container.decode([Int].self, forKey: .values)
            }
        }

        let clidStep: Int
        let sequenceStart: SequenceStart
        let maxSectors: Int
    }

    struct DefaultEarfcn: Decodable, Hashable, Sendable {
        let bandCode: String
        let earfcn: Int
    }

    let gnbidLength: Int
    let identifierKinds: [String]
    let lteSectorRule: LteSectorRule?
    let defaultEarfcns: [DefaultEarfcn]
}
