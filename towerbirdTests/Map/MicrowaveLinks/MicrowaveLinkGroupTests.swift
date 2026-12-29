import CoreLocation
import Foundation
import Testing
@testable import towerbird

struct MicrowaveLinkGroupTests {
    private static let a = (latitude: 50.0, longitude: 19.0)
    private static let b = (latitude: 50.1, longitude: 19.2)

    private static func link(
        _ id: Int,
        permit: String? = "P1",
        licensee: Int? = 1,
        reversed: Bool = false,
        mhz: Double = 18_000,
        polarization: String? = "V",
        width: Double? = nil,
        modulation: String? = nil,
        expiresOn: String? = nil
    ) throws -> MicrowaveLink {
        let (tx, rx) = reversed ? (b, a) : (a, b)
        var permitJSON: [String: Any] = [:]
        permitJSON["number"] = permit
        permitJSON["expiresOn"] = expiresOn
        var json: [String: Any] = [
            "id": id,
            "sourceKey": "uke",
            "permit": permitJSON,
            "frequencyMhz": mhz,
            "tx": ["latitude": tx.latitude, "longitude": tx.longitude],
            "rx": ["latitude": rx.latitude, "longitude": rx.longitude],
        ]
        json["licenseeId"] = licensee
        json["polarization"] = polarization
        json["channelWidthMhz"] = width
        json["modulation"] = modulation
        return try JSONDecoder().decode(MicrowaveLink.self, from: JSONSerialization.data(withJSONObject: json))
    }

    private static func groups(_ links: [MicrowaveLink], today: Date = Calendar.current.startOfDay(for: .now)) -> [MicrowaveLinkGroup] {
        MicrowaveLinkGroup.groups(from: links, today: today) { _ in nil }
    }

    @Test func linksOfOnePermitFormOneGroupInTheOrderFirstSeen() throws {
        let links = try [Self.link(1, permit: "A"), Self.link(2, permit: "B"), Self.link(3, permit: "A", reversed: true)]

        let groups = Self.groups(links)

        #expect(groups.map(\.id) == [1, 2])
        #expect(groups.first?.directions.map(\.id) == [1, 3])
    }

    @Test func linksWithoutAPermitGroupByTheirEndsInEitherDirectionPerLicensee() throws {
        let links = try [
            Self.link(1, permit: nil),
            Self.link(2, permit: "", reversed: true),
            Self.link(3, permit: nil, licensee: 2),
        ]

        #expect(Self.groups(links).map { $0.directions.map(\.id) } == [[1, 2], [3]])
    }

    @Test func oneChannelEachWayIsFDD() throws {
        #expect(MicrowaveLinkGroup.classify(try [Self.link(1), Self.link(2, reversed: true)]) == .fdd)
    }

    @Test func twoPolarizationsOnOneFrequencyAreXPICAndOneIsSD() throws {
        #expect(MicrowaveLinkGroup.classify(try [Self.link(1, polarization: "V"), Self.link(2, polarization: "H")]) == .xpic)
        #expect(MicrowaveLinkGroup.classify(try [Self.link(1, polarization: "V"), Self.link(2, polarization: "V")]) == .sd)
    }

    @Test func twoFrequenciesAreTwoPlusZero() throws {
        let fdd = try [Self.link(1, mhz: 18_000), Self.link(2, mhz: 18_100)]
        let xpic = try [
            Self.link(1, mhz: 18_000, polarization: "V"), Self.link(2, mhz: 18_000, polarization: "H"),
            Self.link(3, mhz: 18_100, polarization: "V"), Self.link(4, mhz: 18_100, polarization: "H"),
        ]
        let uneven = try [Self.link(1, mhz: 18_000, polarization: "V"), Self.link(2, mhz: 18_000, polarization: "H"), Self.link(3, mhz: 18_100)]

        #expect(MicrowaveLinkGroup.classify(fdd) == .fdd2)
        #expect(MicrowaveLinkGroup.classify(xpic) == .xpic2)
        #expect(MicrowaveLinkGroup.classify(uneven) == .unknown)
    }

    @Test func spaceDiversityTakesTheFasterChannelWhereOthersAddUp() throws {
        let narrow = 28 * 7 * 0.85
        let wide = 56 * 7 * 0.85
        let sd = try Self.groups([Self.link(1, width: 28, modulation: "128QAM"), Self.link(2, width: 56, modulation: "128QAM")])
        let fdd2 = try Self.groups([Self.link(1, mhz: 18_000, width: 28, modulation: "128QAM"), Self.link(2, mhz: 18_100, width: 56, modulation: "128QAM")])

        #expect(sd.first?.kind == .sd)
        #expect(sd.first?.speeds.dl == wide)
        #expect(sd.first?.speeds.ul == nil)
        #expect(fdd2.first?.speeds.dl == narrow + wide)
    }

    @Test(arguments: [
        ("128QAM", 7), ("qpsk", 2), ("4096-QAM", 12), ("16384 QAM", 14), ("Adaptive QPSK", 2), ("BPSK", 1),
    ] as [(String, Int)])
    func modulationsGiveTheirBitsPerSymbol(modulation: String, bits: Int) {
        #expect(MicrowaveLinkGroup.modulationBits(modulation) == bits)
    }

    @Test(arguments: ["32768QAM", "100QAM", "OFDM", ""])
    func unknownModulationsGiveNoBits(modulation: String) {
        #expect(MicrowaveLinkGroup.modulationBits(modulation) == nil)
    }

    @Test func aPermitExpiresOnceItsLastDayHasPassed() throws {
        let link = try Self.link(1, expiresOn: "2025-03-10")
        let lastDay = try #require(APIDate.day("2025-03-10"))
        let dayAfter = try #require(APIDate.day("2025-03-11"))

        #expect(Self.groups([link], today: lastDay).first?.isExpired == false)
        #expect(Self.groups([link], today: dayAfter).first?.isExpired == true)
    }
}
