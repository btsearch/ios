enum CoveragePalette {
    static let noSinrOpacity = 0.7

    private static let lightDirections: [UInt32] = [0x2A78D6, 0xEB6834, 0x1BAF7A, 0x8E0D39, 0x43309A, 0xB28DCD]
    private static let darkDirections: [UInt32] = [0x3987E5, 0xD95926, 0x199E70, 0xB22578, 0x6E41DB, 0xD19FF5]

    static let directionCount = lightDirections.count

    static func direction(_ index: Int?, isDark: Bool) -> UInt32 {
        guard let index else { return isDark ? 0x8F9597 : 0x636A6D }
        return (isDark ? darkDirections : lightDirections)[index]
    }

    static func noSinr(isDark: Bool) -> UInt32 {
        isDark ? 0x5C6366 : 0x9AA0A3
    }

    static func outline(isDark: Bool) -> UInt32 {
        isDark ? 0xF3F5F7 : 0x04080B
    }
}
