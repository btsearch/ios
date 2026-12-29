import Foundation
import Testing
@testable import towerbird

struct OfficialSiteTests {
    @Test func aBlankSiteIdFallsBackToTheSourceReference() throws {
        let site = try decoded(OfficialSite.self, #"{"id":1,"siteId":"  ","sourceRef":"PL-1"}"#)

        #expect(site.code == "PL-1")
    }

    @Test func aPermitIsNewOnlyWithinThirtyDays() {
        func permit(createdDaysAgo days: Double?) -> Permit {
            Permit(
                id: 1,
                number: "1/2026",
                kind: .permit,
                expiresOn: nil,
                status: .inService,
                createdAt: days.map { Date.now.addingTimeInterval(-$0 * 24 * 3600) },
                label: Permit.Label(rat: .lte, labelMhz: 800, variant: "commercial", name: "LTE 800"),
                sectors: [],
                datasets: nil
            )
        }

        #expect(permit(createdDaysAgo: 29).isNew)
        #expect(!permit(createdDaysAgo: 30.01).isNew)
        #expect(!permit(createdDaysAgo: 31).isNew)
        #expect(!permit(createdDaysAgo: nil).isNew)
    }
}
