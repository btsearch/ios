import Foundation

// Sending the same body with the same key can't create a second submission or photo
struct SubmissionSendKeys {
    struct Attempt: Codable, Equatable {
        let key: String
        let firstSent: Date
    }

    private var attempts: [String: Attempt] = [:]

    private static let serverMemory: TimeInterval = 24 * 3600

    mutating func key(for body: Data) -> String {
        let digest = body.sha256Hex
        if let attempt = attempts[digest], Date.now.timeIntervalSince(attempt.firstSent) < Self.serverMemory { return attempt.key }
        let attempt = Attempt(key: UUID().uuidString, firstSent: .now)
        attempts[digest] = attempt
        return attempt.key
    }

    // The server repeats a refusal for the same key, so the next try needs a new one
    mutating func forget(_ body: Data) {
        attempts[body.sha256Hex] = nil
    }

    var unanswered: [String: Attempt] {
        attempts.filter { Date.now.timeIntervalSince($0.value.firstSent) < Self.serverMemory }
    }

    func isUnanswered(_ body: Data) -> Bool {
        unanswered[body.sha256Hex] != nil
    }

    mutating func restore(_ kept: [String: Attempt]) {
        attempts.merge(kept) { current, _ in current }
    }
}
