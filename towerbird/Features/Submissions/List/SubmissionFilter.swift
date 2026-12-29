import Foundation

struct SubmissionFilter: Hashable, Codable {
    static let statuses: [Submission.Status] = [.pending, .accepted, .rejected]

    var status: Submission.Status?
    var countryCodes: Set<String> = []
    var operatorIDs: Set<Int> = []

    var activeCount: Int {
        (status == nil ? 0 : 1) + (countryCodes.isEmpty ? 0 : 1) + (operatorIDs.isEmpty ? 0 : 1)
    }

    static func title(of status: Submission.Status?) -> String {
        status?.title ?? String(localized: "All")
    }

    static func storageKey(on server: Server) -> String {
        server.storage.key(.submissionFilters)
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case status, countryCodes, operatorIds
    }

    // The RawRepresentable defaults would encode through rawValue and recurse
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decodeIfPresent(String.self, forKey: .status)
            .flatMap(Submission.Status.init(rawValue:))
            .flatMap { Self.statuses.contains($0) ? $0 : nil }
        countryCodes = try container.decodeIfPresent(Set<String>.self, forKey: .countryCodes) ?? []
        operatorIDs = try container.decodeIfPresent(Set<Int>.self, forKey: .operatorIds) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(status?.rawValue, forKey: .status)
        try container.encode(countryCodes.sorted(), forKey: .countryCodes)
        try container.encode(operatorIDs.sorted(), forKey: .operatorIds)
    }
}

extension SubmissionFilter: RawRepresentable {
    init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8), let filter = try? JSONDecoder().decode(SubmissionFilter.self, from: data) else { return nil }
        self = filter
    }

    var rawValue: String {
        (try? JSONEncoder.stable.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}
