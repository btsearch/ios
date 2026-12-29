import Foundation
import Testing
@testable import towerbird

struct RevisionedRecordTests {
    private static let earlier = "2025-01-01T10:00:00.000Z"
    private static let later = "2025-06-01T10:00:00.000Z"

    private static func station(notes: String, updatedAt: String) throws -> Station {
        var json = StationTestFixtures.station(notes: notes)
        json["updatedAt"] = updatedAt
        return try StationTestFixtures.decode(json)
    }

    private static func location(city: String, updatedAt: String) throws -> Location {
        var json = StationTestFixtures.location
        json["city"] = city
        json["updatedAt"] = updatedAt
        return try StationTestFixtures.decode(json)
    }

    private static func submission(note: String, updatedAt: String) throws -> Submission {
        try StationTestFixtures.decode(["id": "s1", "note": note, "updatedAt": updatedAt])
    }

    @Test
    func aStationIsTheSameUntilItsRevisionChanges() throws {
        #expect(try Self.station(notes: "a", updatedAt: Self.earlier) == Self.station(notes: "b", updatedAt: Self.earlier))
        #expect(try Self.station(notes: "a", updatedAt: Self.earlier) != Self.station(notes: "a", updatedAt: Self.later))
        #expect(try Set([Self.station(notes: "a", updatedAt: Self.earlier), Self.station(notes: "b", updatedAt: Self.earlier)]).count == 1)
    }

    @Test
    func aLocationIsTheSameUntilItsRevisionChanges() throws {
        #expect(try Self.location(city: "Katowice", updatedAt: Self.earlier) == Self.location(city: "Gliwice", updatedAt: Self.earlier))
        #expect(try Self.location(city: "Katowice", updatedAt: Self.earlier) != Self.location(city: "Katowice", updatedAt: Self.later))
    }

    @Test
    func aSubmissionIsTheSameUntilItsRevisionChanges() throws {
        #expect(try Self.submission(note: "a", updatedAt: Self.earlier) == Self.submission(note: "b", updatedAt: Self.earlier))
        #expect(try Self.submission(note: "a", updatedAt: Self.earlier) != Self.submission(note: "a", updatedAt: Self.later))
    }
}
