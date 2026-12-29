import Foundation

struct OperatorSection: Identifiable {
    let countryCode: String
    let operators: [Operator]

    var id: String { countryCode }
}

extension Catalog {
    func operatorSections(for subject: EditSubject) -> [OperatorSection] {
        let codes = subject.station.map { [countryCode(of: $0)].compactMap { $0 } }
            ?? countriesTakingSubmissions.map(\.code)
        var sections = codes.compactMap { code -> OperatorSection? in
            let groups = operators(in: code)
            let operators = groups.main + groups.minor
            return operators.isEmpty ? nil : OperatorSection(countryCode: code, operators: operators)
        }
        if let picked = operatorInfo(subject.operatorID), !sections.contains(where: { $0.operators.contains { $0.id == picked.id } }) {
            sections.append(OperatorSection(countryCode: picked.countryCode ?? "", operators: [picked]))
        }
        return sections
    }

    var acceptsNewStations: Bool { !countriesTakingSubmissions.isEmpty }

    private var countriesTakingSubmissions: [Country] {
        countries.filter { $0.isVisible != false && $0.acceptsSubmissions }
    }

    var hasEditLookups: Bool { isLoaded && !countries.isEmpty }

    func loadEditLookups() async -> Bool {
        if !hasEditLookups { await load() }
        return hasEditLookups
    }
}
