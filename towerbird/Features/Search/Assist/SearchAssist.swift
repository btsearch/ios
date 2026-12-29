import Foundation

enum SearchContext: Equatable {
    case empty
    case word(String)
    case value(keyword: SearchKeyword, committed: [String], typed: String, before: String)
    case text
}

enum SearchProblem: Equatable {
    case unknownKeyword(typed: String, suggestion: String)
    case invalidValue(key: String, value: String)
}

struct SearchValuesAssist: Equatable {
    let keyword: SearchKeyword
    let selected: [String]
    let typed: String
    let insertValue: String
    let isEditing: Bool
}

enum SearchAssist: Equatable {
    case home([SearchKeyword])
    case allFilters([SearchKeyword])
    case keywords([SearchKeyword])
    case values(SearchValuesAssist)

    var page: String {
        switch self {
        case .home: "home"
        case .allFilters: "allFilters"
        case .keywords: "keywords"
        case let .values(values): "values-" + values.keyword.name
        }
    }

    var suggestedKeywords: [SearchKeyword]? {
        guard case let .keywords(keywords) = self else { return nil }
        return Array(keywords.prefix(3))
    }
}

struct SearchAssistPlacement {
    let covering: SearchAssist?
    let keywords: [SearchKeyword]?
    let problem: SearchProblem?
    let offersAddFilter: Bool

    init(_ assist: SearchAssist?, problem: SearchProblem?, offersAddFilter: Bool) {
        keywords = assist?.suggestedKeywords
        covering = keywords == nil ? assist : nil
        self.problem = problem
        self.offersAddFilter = offersAddFilter
    }
}
