import Foundation

// Has to match the server's own channel check and 3GPP catalogue
enum BandChannels {
    private typealias DefaultCode = (code: String, duplex: String?)

    static func holds(_ channel: Int, band: Band) -> Bool {
        guard band.rat == .umts || band.rat == .lte || band.rat == .nr else { return true }
        guard let value = band.rat == .nr ? nrChannelKhz(channel) : channel else { return false }
        let codes = catalogueCodes(for: band)
        return codes.isEmpty || codes.contains { code in
            ranges(of: code, rat: band.rat)?.contains { $0.contains(value) } ?? false
        }
    }

    private static func catalogueCodes(for band: Band) -> [String] {
        if let code = band.code, ranges(of: code, rat: band.rat) != nil { return [code] }
        guard let mhz = band.labelMhz else { return [] }
        let duplex = band.duplex?.uppercased()
        return (defaultCodes[band.rat]?[mhz] ?? [])
            .filter { rule in rule.duplex == nil || duplex == nil || rule.duplex == duplex }
            .map(\.code)
    }

    private static func ranges(of code: String, rat: Rat) -> [ClosedRange<Int>]? {
        switch rat {
        case .umts: umts[code]
        case .lte: lte[code].map { [$0] }
        case .nr: nr[code].map { downlink in downlink.map { [$0] } ?? [] }
        case .gsm, .cdma, .iot, .other: nil
        }
    }

    static func nrChannelKhz(_ channel: Int) -> Int? {
        guard let raster = nrRaster.first(where: { $0.channels.contains(channel) }) else { return nil }
        return raster.referenceKhz + raster.stepKhz * (channel - raster.referenceChannel)
    }

    private static func khz(_ mhz: Double) -> Int {
        Int((mhz * 1000).rounded())
    }

    private static func listed(_ channels: [Int]) -> [ClosedRange<Int>] {
        channels.map { $0...$0 }
    }

    private static let nrRaster: [(channels: ClosedRange<Int>, referenceKhz: Int, referenceChannel: Int, stepKhz: Int)] = [
        (channels: 0...599_999, referenceKhz: 0, referenceChannel: 0, stepKhz: 5),
        (channels: 600_000...2_016_666, referenceKhz: 3_000_000, referenceChannel: 600_000, stepKhz: 15),
        (channels: 2_016_667...3_279_165, referenceKhz: 24_250_080, referenceChannel: 2_016_667, stepKhz: 60),
    ]

    private static let umts: [String: [ClosedRange<Int>]] = [
        "I": [10562...10838],
        "II": [9662...9938] + listed([412, 437, 462, 487, 512, 537, 562, 587, 612, 637, 662, 687]),
        "III": [1162...1513],
        "IV": [1537...1738] + listed([1887, 1912, 1937, 1962, 1987, 2012, 2037, 2062, 2087]),
        "V": [4357...4458] + listed([1007, 1012, 1032, 1037, 1062, 1087]),
        "VI": [4387...4413] + listed([1037, 1062]),
        "VII": [2237...2563] + listed([2587, 2612, 2637, 2662, 2687, 2712, 2737, 2762, 2787, 2812, 2837, 2862, 2887, 2912]),
        "VIII": [2937...3088],
        "IX": [9237...9387],
        "X": [3112...3388] + listed([3412, 3437, 3462, 3487, 3512, 3537, 3562, 3587, 3612, 3637, 3662, 3687]),
        "XI": [3712...3787],
        "XII": [3842...3903] + listed([3932, 3957, 3962, 3987, 3992]),
        "XIII": [4017...4043] + listed([4067, 4092]),
        "XIV": [4117...4143] + listed([4167, 4192]),
        "XIX": [712...763] + listed([787, 812, 837]),
        "XX": [4512...4638],
        "XXI": [862...912],
        "XXII": [4662...5038],
        "XXV": [5112...5413] + listed([6292, 6317, 6342, 6367, 6392, 6417, 6442, 6467, 6492, 6517, 6542, 6567, 6592]),
        "XXVI": [5762...5913] + listed([5937, 5962, 5987, 5992, 6012, 6017, 6037, 6042, 6062, 6067, 6087]),
        "XXXII": [6617...6813] + listed([6837, 6862, 6887, 6912, 6937, 6962, 6987, 7012]),
    ]

    private static let lte: [String: ClosedRange<Int>] = {
        let rows: [(number: Int, downlinkLowMhz: Double, downlinkHighMhz: Double, first: Int)] = [
            (1, 2110, 2170, 0), (2, 1930, 1990, 600), (3, 1805, 1880, 1200), (4, 2110, 2155, 1950), (5, 869, 894, 2400),
            (6, 875, 885, 2650), (7, 2620, 2690, 2750), (8, 925, 960, 3450), (9, 1844.9, 1879.9, 3800), (10, 2110, 2170, 4150),
            (11, 1475.9, 1495.9, 4750), (12, 729, 746, 5010), (13, 746, 756, 5180), (14, 758, 768, 5280), (17, 734, 746, 5730),
            (18, 860, 875, 5850), (19, 875, 890, 6000), (20, 791, 821, 6150), (21, 1495.9, 1510.9, 6450), (22, 3510, 3590, 6600),
            (23, 2180, 2200, 7500), (24, 1525, 1559, 7700), (25, 1930, 1995, 8040), (26, 859, 894, 8690), (27, 852, 869, 9040),
            (28, 758, 803, 9210), (29, 717, 728, 9660), (30, 2350, 2360, 9770), (31, 462.5, 467.5, 9870), (32, 1452, 1496, 9920),
            (33, 1900, 1920, 36000), (34, 2010, 2025, 36200), (35, 1850, 1910, 36350), (36, 1930, 1990, 36950), (37, 1910, 1930, 37550),
            (38, 2570, 2620, 37750), (39, 1880, 1920, 38250), (40, 2300, 2400, 38650), (41, 2496, 2690, 39650), (42, 3400, 3600, 41590),
            (43, 3600, 3800, 43590), (44, 703, 803, 45590), (45, 1447, 1467, 46590), (46, 5150, 5925, 46790), (47, 5855, 5925, 54540),
            (48, 3550, 3700, 55240), (49, 3550, 3700, 56740), (50, 1432, 1517, 58240), (51, 1427, 1432, 59090), (52, 3300, 3400, 59140),
            (53, 2483.5, 2495, 60140), (54, 1670, 1675, 60255), (65, 2110, 2200, 65536), (66, 2110, 2200, 66436), (67, 738, 758, 67336),
            (68, 753, 783, 67536), (69, 2570, 2620, 67836), (70, 1995, 2020, 68336), (71, 617, 652, 68586), (72, 461, 466, 68936),
            (73, 460, 465, 68986), (74, 1475, 1518, 69036), (75, 1432, 1517, 69466), (76, 1427, 1432, 70316), (85, 728, 746, 70366),
            (87, 420, 425, 70546), (88, 422, 427, 70596), (103, 757, 758, 70646), (106, 935, 940, 70656), (111, 1820, 1830, 73386),
        ]
        return Dictionary(uniqueKeysWithValues: rows.map { row in
            ("B\(row.number)", row.first...(row.first + (khz(row.downlinkHighMhz) - khz(row.downlinkLowMhz)) / 100 - 1))
        })
    }()

    private static let nr: [String: ClosedRange<Int>?] = {
        let rows: [(number: Int, downlinkMhz: (low: Double, high: Double)?)] = [
            (1, (2110, 2170)), (2, (1930, 1990)), (3, (1805, 1880)), (5, (869, 894)), (7, (2620, 2690)), (8, (925, 960)),
            (12, (729, 746)), (13, (746, 756)), (14, (758, 768)), (18, (860, 875)), (20, (791, 821)), (24, (1525, 1559)),
            (25, (1930, 1995)), (26, (859, 894)), (28, (758, 803)), (29, (717, 728)), (30, (2350, 2360)), (31, (462.5, 467.5)),
            (34, (2010, 2025)), (38, (2570, 2620)), (39, (1880, 1920)), (40, (2300, 2400)), (41, (2496, 2690)), (46, (5150, 5925)),
            (47, (5855, 5925)), (48, (3550, 3700)), (50, (1432, 1517)), (51, (1427, 1432)), (53, (2483.5, 2495)), (54, (1670, 1675)),
            (65, (2110, 2200)), (66, (2110, 2200)), (67, (738, 758)), (68, (753, 783)), (70, (1995, 2020)), (71, (617, 652)),
            (72, (461, 466)), (74, (1475, 1518)), (75, (1432, 1517)), (76, (1427, 1432)), (77, (3300, 4200)), (78, (3300, 3800)),
            (79, (4400, 5000)), (80, nil), (81, nil), (82, nil), (83, nil), (84, nil), (85, (728, 746)), (86, nil),
            (87, (420, 425)), (88, (422, 427)), (89, nil), (90, (2496, 2690)), (91, (1427, 1432)), (92, (1432, 1517)),
            (93, (1427, 1432)), (94, (1432, 1517)), (95, nil), (96, (5925, 7125)), (97, nil), (98, nil), (99, nil),
            (100, (919.4, 925)), (101, (1900, 1910)), (102, (5925, 6425)), (104, (6425, 7125)), (105, (612, 652)), (106, (935, 940)),
            (109, (1432, 1517)), (110, (1432, 1435)), (257, (26500, 29500)), (258, (24250, 27500)), (259, (39500, 43500)),
            (260, (37000, 40000)), (261, (27500, 28350)), (262, (47200, 48200)), (263, (57000, 71000)),
        ]
        return Dictionary(uniqueKeysWithValues: rows.map { row in
            ("n\(row.number)", row.downlinkMhz.map { khz($0.low)...khz($0.high) })
        })
    }()

    // For a band without a code the server picks the catalogue band by frequency and duplex
    private static let defaultCodes: [Rat: [Int: [DefaultCode]]] = [
        .umts: [
            800: [(code: "VI", duplex: nil)], 850: [(code: "V", duplex: nil)], 900: [(code: "VIII", duplex: nil)],
            1700: [(code: "IV", duplex: nil)], 1800: [(code: "III", duplex: nil)], 1900: [(code: "II", duplex: nil)],
            2100: [(code: "I", duplex: nil)],
        ],
        .lte: [
            700: [(code: "B28", duplex: nil)], 800: [(code: "B20", duplex: nil)], 850: [(code: "B5", duplex: nil)],
            900: [(code: "B8", duplex: nil)], 1800: [(code: "B3", duplex: nil)], 1900: [(code: "B2", duplex: nil)],
            2100: [(code: "B1", duplex: nil)], 2600: [(code: "B7", duplex: "FDD"), (code: "B38", duplex: "TDD")],
            3500: [(code: "B42", duplex: nil)], 3600: [(code: "B43", duplex: nil)],
        ],
        .nr: [
            700: [(code: "n28", duplex: nil)], 800: [(code: "n20", duplex: nil)], 900: [(code: "n8", duplex: nil)],
            1800: [(code: "n3", duplex: nil)], 2100: [(code: "n1", duplex: nil)],
            2600: [(code: "n7", duplex: "FDD"), (code: "n41", duplex: "TDD")], 3500: [(code: "n78", duplex: nil)],
        ],
    ]
}
