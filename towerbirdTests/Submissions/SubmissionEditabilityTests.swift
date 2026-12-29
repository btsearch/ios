import Foundation
import Testing
@testable import towerbird

@MainActor
struct SubmissionEditabilityTests {
    private typealias Fixtures = StationTestFixtures

    enum Case: String, CaseIterable, Sendable {
        case pending, removal, notes, new, unknownOperator, approved, rejected, unknownTechnology, hostChange

        var submission: [String: Any] {
            switch self {
            case .pending:
                Fixtures.submission(id: rawValue)
            case .removal:
                Fixtures.submission(id: rawValue, action: "delete")
            case .notes:
                Fixtures.submission(id: rawValue, changes: ["cells": [
                    ["changeId": 1, "action": "update", "id": 1, "notes": "Roof"],
                    ["changeId": 2, "action": "update", "id": 2],
                    ["changeId": 3, "action": "delete", "id": 3],
                ]])
            case .new:
                Fixtures.submission(id: rawValue, action: "create", station: nil, changes: ["station": ["operatorId": Fixtures.orange]])
            case .unknownOperator:
                Fixtures.submission(id: rawValue, action: "create", station: nil)
            case .approved:
                Fixtures.submission(id: rawValue, status: "accepted")
            case .rejected:
                Fixtures.submission(id: rawValue, status: "rejected")
            case .unknownTechnology:
                Fixtures.submission(id: rawValue, changes: ["cells": [["changeId": 1, "action": "create", "rat": "cdma"]]])
            case .hostChange:
                Fixtures.submission(id: rawValue, changes: ["station": ["operatorId": Fixtures.orange, "hostStationId": NSNull()]])
            }
        }

        var editability: SubmissionEditability {
            switch self {
            case .pending, .removal, .new: .inApp
            case .notes: .unknown
            case .approved, .rejected: .closed
            case .unknownOperator, .unknownTechnology, .hostChange: .onWeb
            }
        }

        var isPending: Bool { self != .approved && self != .rejected }
    }

    @Test(arguments: Case.allCases)
    func onlyPendingSubmissionsTheEditorCanShowAreEditedInTheApp(_ example: Case) throws {
        let catalog = try Fixtures.catalog()
        let submission: Submission = try Fixtures.decode(example.submission)

        #expect(submission.editability(live: nil, catalog: catalog) == example.editability)
        #expect(submission.isPending == example.isPending, "only a pending one can be withdrawn")
    }

    @Test func updatedCellsAreCheckedOnceTheLiveStationIsIn() throws {
        let catalog = try Fixtures.catalog()
        let cells: [[String: Any]] = [
            Fixtures.cell(1, "lte", band: 1, ["enbid": 100, "clid": 1]),
            Fixtures.cell(2, "lte", band: 1, ["enbid": 100, "clid": 2]),
        ]
        let live: Station = try Fixtures.decode(Fixtures.station(cells: cells))
        let submission: Submission = try Fixtures.decode(Case.notes.submission)

        #expect(submission.editability(live: live, catalog: catalog) == .inApp)
    }

    @Test func aNewStationOfAnOperatorTheCatalogLacksIsEditedOnTheWeb() throws {
        let catalog = try Fixtures.catalog()
        let submission: Submission = try Fixtures.decode(
            Fixtures.submission(action: "create", station: nil, changes: ["station": ["operatorId": 99]])
        )

        #expect(submission.editability(live: nil, catalog: catalog) == .onWeb)
    }
}
