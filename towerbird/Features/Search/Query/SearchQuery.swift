import Foundation

struct ParsedSearch: Equatable {
    var tokens: [SearchToken]
    var text: String
}

enum SearchQuery {
    static let minimumTextLength = 3

    private static let filterPattern = regex(#"(^|[\s,])(([a-z][a-z0-9_]*):\s*(?:'([^']*)'|"([^"]*)"|([^\s,'"][^\s,]*(?:,\s*(?![a-z][a-z0-9_]*:)[^\s,'"][^\s,]*)*)))(?:,(?=\s|$))?"#)
    private static let valuePattern = regex(#"(^|\s)([a-z][a-z0-9_]*):\s*((?:[^\s,'"]+,\s*)*)([^\s,'"]*)$"#)
    private static let openDoubleQuote = regex(#"\w+:\s*"[^"]*$"#)
    private static let openSingleQuote = regex(#"\w+:\s*'[^']*$"#)

    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }

    private static func matches(of regex: NSRegularExpression, in text: String) -> [NSTextCheckingResult] {
        regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    static func parse(_ query: String) -> ParsedSearch {
        let string = query as NSString
        var tokens: [SearchToken] = []
        var remaining = ""
        var position = 0

        for match in matches(of: filterPattern, in: query) {
            let lead = match.range(at: 1)
            let raw = match.range(at: 2)
            let name = string.substring(with: match.range(at: 3)).lowercased()
            guard SearchKeyword.named(name) != nil else { continue }

            let valueRange = [4, 5, 6].map { match.range(at: $0) }.first { $0.location != NSNotFound }
            let value = valueRange.map { string.substring(with: $0) } ?? ""
            let values = splitValues(value)
            guard !values.isEmpty else { continue }

            let tokenEnd = match.range.location + match.range.length
            let endsWithComma = match.range.length > lead.length + raw.length
            let bare = match.range(at: 6)
            let isListStillTyped = endsWithComma && bare.location != NSNotFound && bare.length > 0
                && string.substring(from: tokenEnd).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            guard !isListStillTyped else { continue }

            tokens = merge([SearchToken(key: name, values: values)], into: tokens)
            let keepsLead = lead.length > 0 && string.substring(with: lead) != ","
            remaining += string.substring(with: NSRange(location: position, length: lead.location + (keepsLead ? lead.length : 0) - position))
            position = tokenEnd
        }

        remaining += string.substring(from: position)
        return ParsedSearch(tokens: tokens, text: collapseSpaces(remaining))
    }

    // Mirrors how the server reads repeated keys
    static func merge(_ incoming: [SearchToken], into tokens: [SearchToken]) -> [SearchToken] {
        var result = tokens
        for token in incoming {
            guard let index = result.firstIndex(where: { $0.key == token.key }) else {
                result.append(token)
                continue
            }
            if token.keyword?.isMultiValue ?? true {
                result[index].values = adding(token.values, to: result[index].values)
            } else {
                result[index].values = token.values
            }
        }
        return result
    }

    static func adding(_ values: [String], to existing: [String]) -> [String] {
        var result = existing
        for value in values where !result.contains(where: { $0.caseInsensitiveCompare(value) == .orderedSame }) {
            result.append(value)
        }
        return result
    }

    static func toggling(_ value: String, in values: [String]) -> [String] {
        let kept = values.filter { $0.caseInsensitiveCompare(value) != .orderedSame }
        return kept.count == values.count ? values + [value] : kept
    }

    static func splitValues(_ value: String) -> [String] {
        value.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func freeText(in query: String) -> String {
        parse(query).text
    }

    static func query(tokens: [SearchToken], text: String) -> String {
        (tokens.map(\.raw) + [text.trimmingCharacters(in: .whitespacesAndNewlines)])
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func hasUnclosedQuote(_ text: String) -> Bool {
        textBeforeUnclosedQuote(in: text) != nil
    }

    static func textBeforeUnclosedQuote(in text: String) -> String? {
        let starts = (matches(of: openDoubleQuote, in: text) + matches(of: openSingleQuote, in: text)).map(\.range.location)
        return starts.min().map { (text as NSString).substring(to: $0) }
    }

    private static func collapseSpaces(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func context(of text: String, keywords: [SearchKeyword]) -> SearchContext {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .empty }

        let string = text as NSString
        if let match = matches(of: valuePattern, in: text).first {
            let name = string.substring(with: match.range(at: 2)).lowercased()
            if let keyword = keywords.first(where: { $0.name == name }) {
                return .value(
                    keyword: keyword,
                    committed: splitValues(string.substring(with: match.range(at: 3))),
                    typed: string.substring(with: match.range(at: 4)),
                    before: string.substring(to: match.range(at: 2).location)
                )
            }
        }

        let lastWord = text.components(separatedBy: .whitespacesAndNewlines).last ?? ""
        if lastWord.isEmpty || lastWord.contains(":") { return .text }
        return .word(lastWord)
    }

    static func matchKeywords(_ word: String, in keywords: [SearchKeyword]) -> [SearchKeyword] {
        let wanted = TextFolding.fold(word)
        guard !wanted.isEmpty else { return keywords }

        var byPrefix: [SearchKeyword] = []
        var byPart: [SearchKeyword] = []
        var bySummary: [SearchKeyword] = []
        for keyword in keywords {
            if keyword.key.hasPrefix(wanted) {
                byPrefix.append(keyword)
            } else if keyword.key.contains(wanted) {
                byPart.append(keyword)
            } else if TextFolding.fold(String(localized: keyword.summary)).contains(wanted) {
                bySummary.append(keyword)
            }
        }
        return byPrefix + byPart + bySummary
    }

    static func replaceLastWord(in text: String, with replacement: String) -> String {
        var words = text.components(separatedBy: .whitespacesAndNewlines)
        words[words.count - 1] = replacement
        return words.joined(separator: " ")
    }

    static func problem(in query: String, keywords: [SearchKeyword]) -> SearchProblem? {
        let string = query as NSString
        for match in matches(of: filterPattern, in: query) {
            let name = string.substring(with: match.range(at: 3)).lowercased()
            guard !SearchKeyword.serverNames.contains(name),
                  let suggestion = closestKeyword(to: name),
                  keywords.contains(where: { $0.name == suggestion })
            else { continue }
            return .unknownKeyword(typed: name, suggestion: suggestion)
        }

        for token in parse(query).tokens {
            guard let keyword = keywords.first(where: { $0.name == token.key }),
                  let value = token.values.first(where: { !keyword.accepts($0) })
            else { continue }
            return .invalidValue(key: token.key, value: value)
        }
        return nil
    }

    static func replacingKeyword(in query: String, typed: String, with suggestion: String) -> String {
        let pattern = "(^|[\\s,])" + NSRegularExpression.escapedPattern(for: typed) + ":"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = matches(of: regex, in: query).first
        else { return query }
        let string = query as NSString
        return string.replacingCharacters(in: match.range, with: string.substring(with: match.range(at: 1)) + suggestion + ":")
    }

    private static func closestKeyword(to typed: String) -> String? {
        var closest: String?
        var fewestTypos = min(2, typed.count / 3) + 1
        for keyword in SearchKeyword.serverNames {
            let typos = typoCount(typed, keyword)
            guard typos < fewestTypos else { continue }
            closest = keyword
            fewestTypos = typos
        }
        return closest
    }

    private static func typoCount(_ typed: String, _ keyword: String) -> Int {
        let typed = Array(typed)
        let keyword = Array(keyword)
        guard !typed.isEmpty else { return keyword.count }
        guard !keyword.isEmpty else { return typed.count }

        var twoRowsUp: [Int] = []
        var rowAbove = Array(0...keyword.count)
        for row in 1...typed.count {
            var current = [row]
            for column in 1...keyword.count {
                let isSameLetter = typed[row - 1] == keyword[column - 1]
                let isSwappedPair = row > 1 && column > 1 && typed[row - 1] == keyword[column - 2] && typed[row - 2] == keyword[column - 1]
                let replaced = rowAbove[column - 1] + (isSameLetter ? 0 : 1)
                let swapped = isSwappedPair ? twoRowsUp[column - 2] + 1 : replaced
                current.append(min(replaced, swapped, rowAbove[column] + 1, current[column - 1] + 1))
            }
            twoRowsUp = rowAbove
            rowAbove = current
        }
        return rowAbove[keyword.count]
    }
}
