import Foundation

extension StationForm {
    func carriers(of rat: Rat) -> [CellDraft] {
        cells.filter { $0.rat == rat && $0.schema(nil).carriesAreaCode }
    }

    func sharedAreaValue(for rat: Rat) -> String? {
        guard case let .shared(value) = areaCodes[rat] ?? .shared("") else { return nil }
        return value
    }

    func distinctAreaCodeCount(of rat: Rat) -> Int {
        guard let field = rat.areaField else { return 0 }
        return Set(carriers(of: rat).map { $0.values[field] ?? "" }).count
    }

    mutating func setSharedAreaCode(_ value: String, for rat: Rat) {
        let digits = String(value.digitsOnly.prefix(CellField.maxDigits))
        areaCodes[rat] = .shared(digits)
        guard let field = rat.areaField else { return }
        for index in cells.indices where cells[index].rat == rat && cells[index].schema(nil).carriesAreaCode {
            cells[index].values[field] = digits
        }
    }

    mutating func rederiveAreaCodes(_ conventions: EditConventions) {
        for rat in Rat.known { areaCodes[rat] = derivedAreaCode(of: rat) }
        applyAreaCodeRule(conventions)
    }

    mutating func rederiveAreaCode(of rat: Rat, _ conventions: EditConventions) {
        guard sharedAreaValue(for: rat) == nil, conventions.sharesAreaCode(rat) else { return }
        areaCodes[rat] = derivedAreaCode(of: rat)
    }

    mutating func applyAreaCodeRule(_ conventions: EditConventions) {
        for rat in Rat.known {
            let isShared = sharedAreaValue(for: rat) != nil
            if isShared, !conventions.sharesAreaCode(rat) {
                areaCodes[rat] = .perCell
            } else if !isShared, conventions.sharesAreaCode(rat) {
                areaCodes[rat] = derivedAreaCode(of: rat)
            }
        }
    }

    private func derivedAreaCode(of rat: Rat) -> AreaCode {
        guard let field = rat.areaField else { return .perCell }
        let values = carriers(of: rat).map { $0.values[field] ?? "" }
        return Set(values).count > 1 ? .perCell : .shared(values.first ?? "")
    }
}
