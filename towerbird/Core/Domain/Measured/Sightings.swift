import Foundation

struct Sightings: Decodable, Hashable, Sendable {
    let firstSeenOn: String
    let lastSeenOn: String

    var firstDay: Date? { APIDate.day(firstSeenOn) }
    var lastDay: Date? { APIDate.day(lastSeenOn) }
}
