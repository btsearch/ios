import Foundation

struct KeptForm: Codable, Equatable {
    static let currentVersion = 3

    var version = currentVersion
    var base: DraftSnapshot
    var edited: DraftSnapshot
    var sent: KeptSent?
    var sendKeys: [String: SubmissionSendKeys.Attempt]
    var origin: String?

    var isEmpty: Bool { edited == base && sent == nil && sendKeys.isEmpty }
    var photoFiles: Set<String> { Set(edited.photos.added.map(\.fileName)) }

    static func decode(_ data: Data) -> KeptForm? {
        guard let form = try? JSONDecoder().decode(KeptForm.self, from: data), form.version == currentVersion else { return nil }
        return form
    }
}

struct KeptFormSlot: Hashable {
    let name: String
    let origin: String?

    static func station(_ id: Int) -> KeptFormSlot {
        KeptFormSlot(name: "station-\(id)", origin: nil)
    }

    static func submission(_ id: String) -> KeptFormSlot {
        KeptFormSlot(name: "submission-\(id)", origin: nil)
    }

    static let newStation = KeptFormSlot(name: "new", origin: nil)

    static func newStation(fromRegisterSite id: Int) -> KeptFormSlot {
        KeptFormSlot(name: "new-register", origin: "register-\(id)")
    }
}
