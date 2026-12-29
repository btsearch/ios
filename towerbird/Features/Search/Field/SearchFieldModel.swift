import Foundation
import Observation

enum SearchFieldChange {
    case edited, submitted, surfaceChanged
}

@MainActor
@Observable
final class SearchFieldModel {
    struct ValuePicker: Equatable {
        let key: String
        let savedText: String
        var hasToken = true
    }

    private(set) var text = ""
    private(set) var tokens: [SearchToken] = []
    private(set) var picker: ValuePicker?
    private(set) var showsAllFilters = false
    private(set) var isAddingFilter = false
    private(set) var recents: [String] = []

    var surface: SearchSurface = .map {
        didSet {
            guard surface != oldValue else { return }
            closeFilterPages()
            closePicker()
            notify(.surfaceChanged)
        }
    }

    @ObservationIgnored private var observers: [@MainActor (SearchFieldChange) -> Void] = []
    private let recentsKey: String
    private let mapSource: @MainActor () -> MapFilters.Source

    private static let recentsLimit = 5

    init(server: Server, mapSource: @escaping @MainActor () -> MapFilters.Source) {
        recentsKey = server.storage.key(.recentSearches)
        self.mapSource = mapSource
        recents = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
    }

    func observeChanges(_ observer: @escaping @MainActor (SearchFieldChange) -> Void) {
        observers.append(observer)
    }

    var source: MapFilters.Source { surface == .map ? mapSource() : .database }

    var keywords: [SearchKeyword] { SearchKeyword.available(on: surface) }

    var isAssistEnabled: Bool { source.takesSearchQuery }

    var assistPlacement: SearchAssistPlacement {
        SearchAssistPlacement(assist, problem: problem, offersAddFilter: canAddFilter)
    }

    var context: SearchContext {
        guard isAssistEnabled else { return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .empty : .text }
        return SearchQuery.context(of: text, keywords: keywords)
    }

    private var finishedText: String {
        if let picker { return picker.savedText }
        guard isAssistEnabled else { return text }
        if case let .value(_, _, _, before) = context { return before }
        return SearchQuery.textBeforeUnclosedQuote(in: text) ?? text
    }

    var query: String { SearchQuery.query(tokens: tokens, text: finishedText) }

    private var problem: SearchProblem? {
        guard isAssistEnabled else { return nil }
        return SearchQuery.problem(in: query, keywords: keywords)
    }

    var assist: SearchAssist? {
        guard isAssistEnabled else { return nil }
        if let picker {
            guard let keyword = keywords.first(where: { $0.name == picker.key }) else { return nil }
            let existing = token(for: picker.key)
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return .values(SearchValuesAssist(keyword: keyword, selected: existing?.values ?? [], typed: text, insertValue: trimmed, isEditing: existing != nil))
        }
        if showsAllFilters { return .allFilters(keywords) }

        switch context {
        case .empty:
            return tokens.isEmpty || isAddingFilter ? .home(SearchKeyword.frequent(on: surface)) : nil
        case let .value(keyword, committed, typed, _):
            let existing = token(for: keyword.name)
            let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            let insertValue = keyword.isMultiValue ? trimmed : (committed + [trimmed]).filter { !$0.isEmpty }.joined(separator: ",")
            return .values(SearchValuesAssist(
                keyword: keyword,
                selected: SearchQuery.adding(committed, to: existing?.values ?? []),
                typed: typed,
                insertValue: insertValue,
                isEditing: existing != nil
            ))
        case let .word(word):
            let matches = SearchQuery.matchKeywords(word, in: keywords)
            return matches.isEmpty ? nil : .keywords(matches)
        case .text:
            return nil
        }
    }

    private var canAddFilter: Bool {
        isAssistEnabled && picker == nil && !showsAllFilters && !isAddingFilter && !tokens.isEmpty && context == .empty
    }

    func updateText(_ typed: String) {
        let newText = Self.straighteningQuotes(typed)
        guard newText != text else { return }
        text = newText
        if picker != nil {
            if newText.hasSuffix(" "), newText.trimmingCharacters(in: .whitespaces).isEmpty {
                closePicker()
                notify(.edited)
            }
            return
        }
        closeFilterPages()
        if isAssistEnabled, newText.last?.isWhitespace == true, !SearchQuery.hasUnclosedQuote(newText) {
            commitFilters(in: newText, keepsSpace: true)
        }
        notify(.edited)
    }

    func updateTokens(_ newTokens: [SearchToken]) {
        guard newTokens != tokens else { return }
        tokens = newTokens
        if let picker, picker.hasToken, token(for: picker.key) == nil {
            self.picker = nil
            // The field's clear button empties both, which shouldn't bring the saved text back
            text = newTokens.isEmpty && text.isEmpty ? "" : Self.resumed(picker.savedText)
        }
        notify(.edited)
    }

    func submit() {
        if let picker {
            self.picker = nil
            text = picker.savedText
        }
        closeFilterPages()
        if isAssistEnabled {
            var finished = text.trimmingCharacters(in: .whitespacesAndNewlines)
            while finished.hasSuffix(",") { finished.removeLast() }
            commitFilters(in: finished, keepsSpace: false)
        }
        remember()
        notify(.submitted)
    }

    func apply(_ query: String) {
        let parsed = SearchQuery.parse(query)
        picker = nil
        closeFilterPages()
        tokens = parsed.tokens
        text = parsed.text
        notify(.edited)
    }

    func choose(_ keyword: SearchKeyword) {
        closeFilterPages()
        text = SearchQuery.replaceLastWord(in: text, with: keyword.key)
        notify(.edited)
    }

    func pick(_ value: String, adding: Bool = false) {
        guard case let .values(values) = assist else { return }
        let keyword = values.keyword
        let picked: [String]
        if !keyword.isMultiValue {
            picked = [value]
        } else if adding {
            picked = SearchQuery.adding(SearchQuery.splitValues(value), to: values.selected)
        } else {
            picked = SearchQuery.toggling(value, in: values.selected)
        }

        if var picker {
            setToken(keyword.name, values: picked)
            picker.hasToken = !picked.isEmpty
            self.picker = picker
            if adding { text = "" }
            notify(.edited)
            return
        }

        guard case let .value(_, _, _, before) = context else { return }
        setToken(keyword.name, values: picked)
        let base = Self.trimmingEnd(before)
        if picked.isEmpty {
            text = before + keyword.key
        } else if keyword.isMultiValue {
            picker = ValuePicker(key: keyword.name, savedText: base)
            text = ""
        } else {
            text = Self.resumed(base)
        }
        notify(.edited)
    }

    func goBack() {
        if picker != nil {
            closePicker()
            notify(.edited)
        } else if showsAllFilters {
            showsAllFilters = false
        } else if isAddingFilter {
            isAddingFilter = false
        } else if case let .value(_, _, _, before) = context {
            text = before
            notify(.edited)
        }
    }

    func removeEditedFilter() {
        if let picker {
            setToken(picker.key, values: [])
            closePicker()
        } else if case let .value(keyword, _, _, before) = context {
            setToken(keyword.name, values: [])
            text = before
        }
        notify(.edited)
    }

    func showAllFilters() {
        showsAllFilters = true
    }

    func addFilter() {
        isAddingFilter = true
    }

    func fixProblem() {
        guard case let .unknownKeyword(typed, suggestion) = problem else { return }
        apply(SearchQuery.replacingKeyword(in: query, typed: typed, with: suggestion))
    }

    private func closePicker() {
        guard let picker else { return }
        self.picker = nil
        text = Self.resumed(picker.savedText)
    }

    private func closeFilterPages() {
        showsAllFilters = false
        isAddingFilter = false
    }

    private func commitFilters(in text: String, keepsSpace: Bool) {
        let parsed = SearchQuery.parse(text)
        guard !parsed.tokens.isEmpty else { return }
        tokens = SearchQuery.merge(parsed.tokens, into: tokens)
        self.text = keepsSpace ? Self.resumed(parsed.text) : parsed.text
    }

    private func token(for key: String) -> SearchToken? {
        tokens.first { $0.key == key }
    }

    private func setToken(_ key: String, values: [String]) {
        if let index = tokens.firstIndex(where: { $0.key == key }) {
            if values.isEmpty {
                tokens.remove(at: index)
            } else {
                tokens[index].values = values
            }
        } else if !values.isEmpty {
            tokens.append(SearchToken(key: key, values: values))
        }
    }

    private static func resumed(_ text: String) -> String {
        text.isEmpty ? "" : text + " "
    }

    private static func straighteningQuotes(_ text: String) -> String {
        guard text.contains(where: { "“”„‘’‚".contains($0) }) else { return text }
        return String(text.map { character -> Character in
            if "“”„".contains(character) { return "\"" }
            if "‘’‚".contains(character) { return "'" }
            return character
        })
    }

    private static func trimmingEnd(_ text: String) -> String {
        var result = text
        while result.last?.isWhitespace == true { result.removeLast() }
        return result
    }

    func remember() {
        let value = query
        guard !value.isEmpty, !tokens.isEmpty || SearchQuery.freeText(in: value).count >= SearchQuery.minimumTextLength, recents.first != value else { return }
        recents.removeAll { $0 == value }
        recents.insert(value, at: 0)
        recents = Array(recents.prefix(Self.recentsLimit))
        UserDefaults.standard.set(recents, forKey: recentsKey)
    }

    func forget(_ query: String) {
        recents.removeAll { $0 == query }
        UserDefaults.standard.set(recents, forKey: recentsKey)
    }

    private func notify(_ change: SearchFieldChange) {
        for observer in observers { observer(change) }
    }
}
