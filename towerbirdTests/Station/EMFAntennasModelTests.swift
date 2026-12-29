import Foundation
import Testing
@testable import towerbird

@MainActor
struct EMFAntennasModelTests {
    private func report(
        _ url: String,
        kind: EMFReport.Kind = .measurement,
        measuredOn: String? = nil,
        registeredOn: String? = nil,
        laboratory: String? = "Lab",
        hasTable: Bool
    ) -> EMFReport {
        EMFReport(
            kind: kind,
            url: url,
            measuredOn: measuredOn,
            registeredOn: registeredOn,
            publishedAt: nil,
            laboratoryName: laboratory,
            filerName: kind == .filing ? "Orange" : nil,
            installationDocumentUrl: nil,
            hasAntennaTable: hasTable
        )
    }

    private var reports: [EMFReport] {
        [
            report("new", measuredOn: "2026-10-01", laboratory: "Laboratorium", hasTable: true),
            report("filing", kind: .filing, registeredOn: "2026-11-01", laboratory: nil, hasTable: false),
            report("old", measuredOn: "2025-03-12", laboratory: "Laboratorium", hasTable: true),
            report("no-table", measuredOn: "2025-06-01", hasTable: false),
        ]
    }

    @Test func theViewerListsLabReportsAndComparesWithTheNextOlderOne() {
        let model = EMFAntennasModel(target: .database(1862), reports: reports, shownURL: "new")

        #expect(model.reports.map(\.url) == ["new", "old"])
        #expect(model.shownIndex == 0)
        #expect(model.olderReport?.url == "old")
        #expect(model.comparisonURL == nil)

        model.isComparing = true
        #expect(model.comparisonURL == "old")
    }

    @Test func switchingReportsStopsComparingAndClearsTheSelection() {
        let model = EMFAntennasModel(target: .database(1862), reports: reports, shownURL: "new")
        model.isComparing = true
        model.selectedDirection = .degrees(120)

        model.showReport("old")

        #expect(!model.isComparing)
        #expect(model.selectedDirection == nil)
        #expect(model.shownIndex == 1)
        #expect(model.olderReport == nil)
        #expect(model.alternativeReport?.url == "new", "the oldest report offers the newer one instead")
    }

    @Test func onlyTheNewestGeneratedReportIsMarkedLatest() {
        let withTable = report("old", measuredOn: "2025-01-01", hasTable: true)
        let filing = report("filing", kind: .filing, measuredOn: "2026-12-01", hasTable: false)

        let model = EMFAntennasModel(target: .database(1862), reports: [withTable, filing], shownURL: "old")
        #expect(model.isLatest("old"))
        #expect(model.latestURL == "old")

        let newer = report("new", measuredOn: "2026-06-01", hasTable: false)
        let behindNewer = EMFAntennasModel(target: .database(1862), reports: [withTable, filing, newer], shownURL: "old")
        #expect(behindNewer.latestURL == nil, "a newer report without a table isn't in the viewer")
    }

    @Test func aReportPickedAgainWhileItsCancelledLoadRunsStillGetsItsTable() async throws {
        let released = DispatchSemaphore(value: 0)
        let isAsked = SwitchingAccounts.Switch()
        let accounts = try SwitchingAccounts("emf-picked-again-tests.invalid") { _, _ in
            isAsked.isOn = true
            released.wait()
            return (200, #"{"data":{"antennas":[{"azimuth":120}]}}"#)
        }
        let catalog = try Catalog.signedOut(on: Server.parse("emf-picked-again-catalog.invalid").get())
        let records = RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog)
        let model = EMFAntennasModel(target: .database(1862), reports: reports, shownURL: "new")

        let left = Task { await model.load("new", records: records) }
        try await waitUntil { isAsked.isOn }
        left.cancel()
        let pickedAgain = Task { await model.load("new", records: records) }
        await Task.yield()
        released.signal()
        await left.value
        await pickedAgain.value

        guard case let .ready(table) = model.content else {
            Issue.record("The table isn't shown")
            return
        }
        #expect(table.antennaCount == 1)
    }
}
