import Foundation

struct EditSubject: Hashable {
    let station: Station?
    let operatorID: Int?
    let regionCountry: String?

    var changesOperator: Bool { station.map { $0.operatorId != operatorID } ?? false }
}

extension EditSubject {
    init(station: Station) {
        self.init(station: station, operatorID: station.operatorId, regionCountry: nil)
    }

    init(newStationFrom site: OfficialSite) {
        self.init(station: nil, operatorID: site.operatorId, regionCountry: site.location?.regionCountryCode)
    }

    @MainActor
    init(reopening submission: Submission, live: Station?, catalog: Catalog) {
        let proposed = submission.changes.station?.operatorId
        self.init(
            station: live,
            operatorID: proposed ?? live?.operatorId,
            regionCountry: catalog.countryCode(forRegionID: submission.changes.location?.regionId)
        )
    }
}

extension Catalog {
    func operatorInfo(for subject: EditSubject) -> Operator? {
        if let station = subject.station, !subject.changesOperator { return operatorInfo(for: station) }
        return operatorInfo(subject.operatorID)
    }

    func countryCode(of subject: EditSubject) -> String? {
        subject.regionCountry
            ?? subject.station?.location.flatMap { countryCode(of: $0) }
            ?? operatorInfo(subject.operatorID)?.countryCode
            ?? subject.station.flatMap { operatorInfo(for: $0)?.countryCode }
    }

    func editConventions(for subject: EditSubject) -> EditConventions {
        EditConventions(country: country(countryCode(of: subject)), operator: operatorInfo(for: subject))
    }
}
