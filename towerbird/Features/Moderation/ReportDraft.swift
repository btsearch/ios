import Foundation

struct ReportDraft: Equatable {
    static let maxNoteLength = 500

    var reason: ReportReason?
    var note = ""

    var isNoteRequired: Bool { reason == .other }

    var trimmedNote: String? { note.nonBlankValue }

    var canSend: Bool { reason != nil && (!isNoteRequired || trimmedNote != nil) }
}
