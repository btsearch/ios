import Foundation

struct SearchMarks {
    var siteID: [String] = []
    var place: [String] = []
    var networksID: [String] = []
}

extension SearchMarks {
    init(match: SearchMatch?, freeText: String) {
        let text = freeText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let match, !match.isSimilar else { return }
        switch match.knownField {
        case .siteId:
            siteID = [text]
        case .city, .address:
            let words = text.split(separator: " ").map(String.init).sorted { $0.count > $1.count }
            place = ([text] + words).filter { $0.count >= 2 }
        case .networksId:
            networksID = [text] + [match.value].compactMap { $0 }.filter { !$0.isEmpty }
        case .networksName, .operatorName, .cid, .longCid, .enbid, .eci, .gnbid, .nci, nil:
            break
        }
    }
}
