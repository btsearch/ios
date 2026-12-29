import Foundation
import Testing
@testable import towerbird

struct EstimatedSiteDetailsTests {
    private static func site(
        placement: EstimatedSite.Placement? = nil,
        people: Int? = nil,
        status: EstimatedSite.Status = .unmatched,
        matched: Int? = nil,
        suggested: Int? = nil,
        isPublic: Bool = true,
        lastSeenOn: String? = nil,
        timingAdvanceShare: Double = 0.5,
        reasons: Set<EstimatedSite.NotPublicReason> = []
    ) -> EstimatedSite {
        .fixture(
            id: 9, node: .enb(60213), placement: placement, people: people, status: status, matched: matched, suggested: suggested,
            isPublic: isPublic, isMine: !isPublic, lastSeenOn: lastSeenOn,
            evidence: .init(places: 1, days: 1, timingAdvanceShare: timingAdvanceShare), notPublicReasons: reasons
        )
    }

    private static func details(_ site: EstimatedSite, names: PlacementNames = .init()) -> EstimatedSiteDetails {
        EstimatedSiteDetails(EstimatedStation(operatorID: site.operatorId, sites: [site]), names: names)
    }

    @Test
    func theStationsCountOnlyInTheirStatus() {
        #expect(Self.details(Self.site(status: .suggested, matched: 3, suggested: 4)).linked == LinkedStation(stationID: 4, isMatched: false))
        #expect(Self.details(Self.site(status: .matched, matched: 3, suggested: 4)).linked == LinkedStation(stationID: 3, isMatched: true))
        #expect(Self.details(Self.site(matched: 3, suggested: 4)).linked == nil)
    }

    @Test
    func anOwnSiteMeasuredByOnePersonWasMeasuredByYou() {
        #expect(Self.details(Self.site(people: 1, isPublic: false)).measuredBy == .you)
        #expect(Self.details(Self.site(people: 1)).measuredBy == .people(1))
        #expect(Self.details(Self.site(people: 4, isPublic: false)).measuredBy == .people(4))
        #expect(Self.details(Self.site()).measuredBy == nil)
    }

    @Test
    func aSiteAtItsStationIsNotApproximateAndNamesTheAddress() {
        let atStation = Self.details(Self.site(placement: .atStation(stationID: 3, address: "Długa 5 ", city: "Poznań")))
        let bare = Self.details(Self.site(placement: .atStation(stationID: 3, address: nil, city: " ")))
        let fitted = Self.details(Self.site(placement: .fit(radiusMeters: 350, confidence: 0.9)))

        #expect(atStation.isAtStation)
        #expect(atStation.placement == .atStation(address: "Długa 5, Poznań"))
        #expect(bare.placement == .atStation(address: nil))
        #expect(!fitted.isAtStation)
        #expect(fitted.placement == .within(radiusMeters: 350, confidence: 0.9))
        #expect(Self.details(Self.site(placement: .snap(.location(address: "Polna 3", city: nil), probability: 0.8))).placement == .atLocation(address: "Polna 3", probability: 0.8))
    }

    @Test
    func theRadiusLineExplainsItselfAndTheStationLineDoesNot() throws {
        let within = try #require(Self.details(Self.site(placement: .fit(radiusMeters: 350, confidence: 0.9))).placementLine(units: .metric))
        let atStation = try #require(Self.details(Self.site(placement: .atStation(stationID: 3, address: nil, city: nil))).placementLine(units: .metric))

        #expect(within.text.contains("350"))
        #expect(within.text.contains("90"))
        #expect(within.hint != nil)
        #expect(atStation.hint == nil)
        #expect(Self.details(Self.site()).placementLine(units: .metric) == nil)
    }

    @Test
    func onlyALooseFitWithoutTimingAdvancesHasTooFewReadings() {
        let fit = EstimatedSite.Placement.fit(radiusMeters: 900, confidence: 0.95)
        let tooFew = Self.site(placement: fit, isPublic: false, timingAdvanceShare: 0, reasons: [.unconfirmed, .looseFit])
        let wide = Self.site(placement: fit, isPublic: false, timingAdvanceShare: 0.2, reasons: [.looseFit])
        let unconfirmed = Self.site(placement: fit, isPublic: false, timingAdvanceShare: 0, reasons: [.unconfirmed])
        let snapped = Self.site(placement: .snap(.estimatedSite(4), probability: 0.3), isPublic: false, timingAdvanceShare: 0, reasons: [.looseFit])

        #expect(Self.details(tooFew).placement == .tooFewReadings)
        #expect([tooFew, wide, unconfirmed, snapped].map(\.hasTooFewReadings) == [true, false, false, false])
        #expect([tooFew, wide, unconfirmed, snapped].map(\.radiusMeters) == [nil, 900, 900, nil])
    }

    @Test
    func theOnlyYouNoteWaitsForConfirmationAlone() {
        #expect(Self.details(Self.site(isPublic: false, reasons: [.unconfirmed])).isOwnNoteShown)
        #expect(!Self.details(Self.site(isPublic: false, reasons: [.unconfirmed, .looseFit])).isOwnNoteShown)
        #expect(!Self.details(Self.site(isPublic: false, reasons: [.possibleSmallCell])).isOwnNoteShown)
        #expect(!Self.details(Self.site()).isOwnNoteShown)
    }

    @Test
    func aSnapWithoutANameYetIsAKnownPlace() throws {
        let site = Self.site(placement: .snap(.estimatedSite(4), probability: 0.8))
        let unnamed = try #require(Self.details(site).placementLine(units: .metric))
        let named = try #require(Self.details(site, names: PlacementNames(site: "Red 4G 7")).placementLine(units: .metric))

        #expect(!unnamed.text.contains("Red 4G 7"))
        #expect(named.text.contains("Red 4G 7"))
        #expect(named.hint == unnamed.hint)
    }

    @Test
    func theLastDayMeasuredIsRead() throws {
        let lastSeen = try #require(Self.details(Self.site(lastSeenOn: "2026-12-12")).lastSeen)
        #expect(Calendar.current.dateComponents([.year, .month, .day], from: lastSeen) == DateComponents(year: 2026, month: 12, day: 12))
        #expect(Self.details(Self.site()).lastSeenText == nil)
    }

    @Test
    func aSiteAtItsStationSaysHowFarTheMeasurementsAlonePutIt() throws {
        let spotted = Self.details(Self.site(placement: .atStation(stationID: 3, address: nil, city: nil, spotMeters: 420)))
        let line = try #require(spotted.placementLine(units: .metric))

        #expect(spotted.placement == .atStation(address: nil, spotMeters: 420))
        #expect(line.detail?.contains("420") == true)
        #expect(Self.details(Self.site(placement: .atStation(stationID: 3, address: nil, city: nil))).placementLine(units: .metric)?.detail == nil)
    }
}
