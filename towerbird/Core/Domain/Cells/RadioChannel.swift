struct RadioChannel: Hashable, Sendable {
    let rat: Rat
    let number: Int

    init?(rat: Rat, earfcn: Int?, arfcn: Int?) {
        let number: Int? = switch rat {
        case .lte: earfcn
        case .nr: arfcn
        case .umts, .gsm, .cdma, .iot, .other: nil
        }
        guard let number else { return nil }
        self.rat = rat
        self.number = number
    }
}
