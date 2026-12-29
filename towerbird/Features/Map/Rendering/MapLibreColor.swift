enum MapLibreColor {
    static func rgba(_ value: UInt32, alpha: Double = 1) -> [Any] {
        ["rgba", Int((value >> 16) & 0xFF), Int((value >> 8) & 0xFF), Int(value & 0xFF), alpha]
    }
}
