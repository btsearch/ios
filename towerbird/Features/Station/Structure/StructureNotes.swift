import Foundation

enum StructureNotes {
    enum Language {
        case pl, en

        static var current: Language {
            Bundle.main.appLanguageCode.hasPrefix("pl") ? .pl : .en
        }
    }

    static func phrase(type: StructureType, note: String, language: Language) -> String? {
        if noteNames(type, note: note) { return note }
        return continuation(of: type.title, note: note, language: language)
    }

    static func formerOwnerRemark(_ note: String) -> String? {
        guard formerOwnerOnly.matches(fold(note)) else { return nil }
        return enclosingBrackets.replacing(in: note.trimmingCharacters(in: .whitespacesAndNewlines), with: "$1")
    }

    private static func noteNames(_ type: StructureType, note: String) -> Bool {
        let folded = foldNote(note)
        return [formerPhrase.replacing(in: folded, with: " "), folded].contains { matchType($0) == type.rawValue }
    }

    private static func continuation(of typeName: String, note: String, language: Language) -> String? {
        let folded = fold(note)
        let rules = continuationRules(language)
        if formerStart.matches(folded) { return nil }
        if rules.words.matches(folded) { return "\(typeName) \(note.prefix(1).lowercased())\(note.dropFirst())" }
        if rules.names.matches(folded) { return "\(typeName) \(note)" }
        return nil
    }

    private static func matchType(_ folded: String) -> String? {
        for language in [Language.pl, .en] {
            if let rule = typeRules(language).first(where: { $0.pattern.matches(folded) }) { return rule.type }
        }
        return nil
    }

    private static func fold(_ text: String) -> String {
        whitespace.replacing(in: TextFolding.fold(text), with: " ").trimmingCharacters(in: .whitespaces)
    }

    private static func foldNote(_ note: String) -> String {
        whitespace.replacing(in: formerRemark.replacing(in: fold(note), with: " "), with: " ")
    }

    private static let formerWords = "dawniej|wczesniej|poprzednio|formerly|previously"
    private static let plPrepositions = "przy|kolo|obok|blisko|niedaleko|naprzeciw(ko)?|na|nad|pod|przed|za|w|we|z|ze|u|od|do|wzdluz|wsrod|miedzy|poza"
    private static let plAdjective =
        "(stalow|metalow|ceglan|murowan|zelbetow|betonow|strunobetonow|kratow|rurow|drewnian|kamienn|wolnostojac|tymczasow|nisk|wysok|widokow|obserwacyjn|radiow|telewizyjn)(ie|y|a|e|i)"

    private static let whitespace = Pattern(#"\s+"#)
    private static let formerRemark = Pattern(#"\((dawn|byl|d\. |formerly|previously)[^()]*\)"#)
    private static let formerPhrase = Pattern(#"\b(dawn\w*|byl(a|e|y|ego|ej|ych|ym|ymi)?|former)\b[^,;()/-]*?(?=\s(na|przy|obok|kolo|on|at|near)\s|[,;()/-]|$)"#)
    private static let formerStart = Pattern(#"^\(?(\#(formerWords))\b"#)
    private static let formerOwnerOnly = Pattern(#"^(\((\#(formerWords)) [^()]*\)|(\#(formerWords)) (?!.* - )[^()/]*)$"#)
    private static let enclosingBrackets = Pattern(#"^\((.*)\)$"#)

    private static let plWords = Pattern(#"^((\#(plPrepositions))\b|(\#(plAdjective) )*\#(plAdjective)($|[,;(/-]| [,;(/-]| (\#(plPrepositions))\b))"#)
    private static let plNames = Pattern(#"^([(/]|\S*(ego|ej|ych|ich|ni|cy|cji|ji|ii|u)\b|\S*[yi] \S*(ego|ej|ych|ich)\b|\S*ow \S*(ych|ich)\b)"#)
    private static let enWords = Pattern(#"^(at|near|by|next to|behind|beside|opposite|of|in|inside|outside)\b"#)
    private static let enNames = Pattern(#"^[(/]"#)

    private static func continuationRules(_ language: Language) -> (words: Pattern, names: Pattern) {
        switch language {
        case .pl: (plWords, plNames)
        case .en: (enWords, enNames)
        }
    }

    private static func typeRules(_ language: Language) -> [(pattern: Pattern, type: String)] {
        switch language {
        case .pl: plTypeRules
        case .en: enTypeRules
        }
    }

    private static let plTypeRules: [(pattern: Pattern, type: String)] = [
        (Pattern(#"\bwiez[ay] cisnien|\bzbiornik\w* wiezow"#), "waterTower"),
        (Pattern(#"\boswietleniow"#), "floodlightTower"),
        (Pattern(#"\bmaszt[^,;()]*\b(na|z) (dach|budyn|blok|kamienic|biurowc|hal|zabudow)|\bdach\w* .*\bmaszt"#), "rooftopMast"),
        (Pattern(#"\bwiez\w*[^,;()]*\bna dach"#), "rooftop"),
        (Pattern(#"\bprzestawn"#), "relocatableMast"),
        (Pattern(#"\bmobiln"#), "mobileMast"),
        (Pattern(#"\bkomin(?!iar)"#), "chimney"),
        (Pattern(#"\bstrunobet"#), "concreteTower"),
        (Pattern(#"\bmaszt"#), "mast"),
        (Pattern(#"\bkratow"#), "latticeTower"),
        (Pattern(#"\brurow"#), "tubularTower"),
        (Pattern(#"\bwiez\w* (\w+ )?(zelbet|betonow)"#), "concreteTower"),
        (Pattern(#"\bkosciol|\bkoscieln|\bkaplic|\bklasztor|\bdzwonnic|katedr|\bbazylik|\bcerk(iew|wi)\b|\bsobor\b|\bsanktuar|\bkolegiat|\bsynagog"#), "church"),
        (Pattern(#"\bwiez[ay] (budynku|ratusz|zamk|zegarow|remizy|urzedu|dworca|bramy|szkoly|kamienicy|biblioteki)|\bwiezyczk"#), "buildingTower"),
        (Pattern(#"\belewacj"#), "facade"),
        (Pattern(#"\bsilos|\belewator"#), "silo"),
        (Pattern(#"\bpylon|\breklam"#), "advertisingPylon"),
        (Pattern(#"\blatarni\w* morsk"#), "tower"),
        (Pattern(#"\bslup(a|ie|y)?\b|\blatarni"#), "pole"),
        (Pattern(#"\btunel|\bmetro\b|\bstacj\w* metra|\blinia m\d\b"#), "tunnel"),
        (Pattern(#"\bwewnatrz"#), "indoor"),
        (Pattern(#"\bwiez[aey]\b"#), "tower"),
        (Pattern(#"\bdach(u|em|y)?\b"#), "rooftop"),
    ]

    private static let enTypeRules: [(pattern: Pattern, type: String)] = [
        (Pattern(#"\bwater tower"#), "waterTower"),
        (Pattern(#"\bfloodlight"#), "floodlightTower"),
        (Pattern(#"\brooftop mast"#), "rooftopMast"),
        (Pattern(#"\brelocatable|\bballast"#), "relocatableMast"),
        (Pattern(#"\bmobile mast|\bcell on wheels"#), "mobileMast"),
        (Pattern(#"\bchimney"#), "chimney"),
        (Pattern(#"\blattice"#), "latticeTower"),
        (Pattern(#"\bmonopole|\btubular"#), "tubularTower"),
        (Pattern(#"\bconcrete"#), "concreteTower"),
        (Pattern(#"\bchurch|\bchapel|\bcathedral|\bbasilica|\babbey|\bminster\b|\bbelfry|\bsynagogue|\bmosque"#), "church"),
        (Pattern(#"\bclock tower|\btown hall tower|\bcastle tower"#), "buildingTower"),
        (Pattern(#"\bfacade"#), "facade"),
        (Pattern(#"\bsilo"#), "silo"),
        (Pattern(#"\btunnel"#), "tunnel"),
        (Pattern(#"\bbillboard|\badvertising"#), "advertisingPylon"),
        (Pattern(#"\bpole\b|\blamp ?post|\bstreet ?light|\bpylon"#), "pole"),
        (Pattern(#"\bindoor"#), "indoor"),
        (Pattern(#"\btower\b"#), "tower"),
        (Pattern(#"\bmast\b"#), "mast"),
        (Pattern(#"\broof"#), "rooftop"),
    ]
}

private struct Pattern {
    let regex: NSRegularExpression?

    init(_ pattern: String) {
        do {
            regex = try NSRegularExpression(pattern: pattern)
        } catch {
            assertionFailure("Invalid structure note pattern \(pattern): \(error)")
            regex = nil
        }
    }

    func matches(_ text: String) -> Bool {
        regex?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    func replacing(in text: String, with template: String) -> String {
        regex?.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template) ?? text
    }
}
