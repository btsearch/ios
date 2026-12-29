import Foundation

struct StructureSummary {
    let type: StructureType?
    let typeText: String?
    let owner: String?
    let note: String?

    var isEmpty: Bool { typeText == nil && owner == nil && note == nil }

    init(_ structure: Structure?, language: StructureNotes.Language = .current) {
        let type = structure?.type
        let note = structure?.note?.nonBlankOriginal
        let phrase = type.flatMap { type in note.flatMap { StructureNotes.phrase(type: type, note: $0, language: language) } }
        let remark = structure?.owner == nil ? nil : note.flatMap { StructureNotes.formerOwnerRemark($0) }
        self.type = type
        typeText = phrase ?? type?.title
        owner = structure?.owner.map { owner in remark.map { "\(owner.name) (\($0))" } ?? owner.name }
        self.note = phrase == nil && remark == nil ? note : nil
    }
}
