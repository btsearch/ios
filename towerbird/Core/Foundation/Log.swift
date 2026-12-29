import Foundation
import os

extension Logger {
    static let api = Logger(subsystem: subsystem, category: "api")
    static let auth = Logger(subsystem: subsystem, category: "auth")
    static let catalog = Logger(subsystem: subsystem, category: "catalog")
    static let location = Logger(subsystem: subsystem, category: "location")
    static let map = Logger(subsystem: subsystem, category: "map")
    static let search = Logger(subsystem: subsystem, category: "search")

    private static let subsystem = Bundle.main.bundleIdentifier ?? "towerbird"
}
