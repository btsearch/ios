import Foundation

extension Date {
    private static let recentSpan: TimeInterval = 30 * 24 * 3600

    var isRecent: Bool {
        Date.now.timeIntervalSince(self) < Self.recentSpan
    }
}
