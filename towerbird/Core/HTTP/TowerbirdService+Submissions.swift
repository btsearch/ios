import Foundation

extension TowerbirdService {
    private struct CreatedSubmission: Decodable, Sendable {
        let id: String
    }

    // The server refuses a repeated idempotency key if the JSON keys change order
    static func submissionBody(_ change: SubmissionChange) throws -> Data {
        try JSONEncoder.stable.encode([change])
    }

    func createSubmission(_ body: Data, idempotencyKey: String) async throws -> String {
        let endpoint = Endpoint(.post, "/submissions", body: body, contentType: "application/json", idempotency: .key(idempotencyKey))
        let created: [CreatedSubmission] = try await api.data(endpoint)
        guard let id = created.first?.id else { throw APIError.decoding("The server returned no submission") }
        return id
    }

    private static let submissionInclude = "station.location"
    private static let submissionPageSize = 25

    func submissions(
        status: Submission.Status?,
        countryCodes: Set<String>,
        operatorIDs: Set<Int>,
        query: String,
        cursor: String? = nil
    ) async throws -> Page<Submission> {
        var items = [
            URLQueryItem(name: "include", value: Self.submissionInclude),
            URLQueryItem(name: "sort", value: "-createdAt"),
            URLQueryItem(name: "limit", value: String(Self.submissionPageSize))
        ]
        items.add("statuses", status?.rawValue)
        items.add("countryCodes", list: countryCodes.sorted())
        items.add("operatorIds", list: operatorIDs.sorted())
        items.add("q", query)
        items.add("cursor", cursor)
        return try await api.page(Endpoint(.get, "/submissions", query: items, auth: .required), as: Submission.self)
    }

    func submission(_ id: String) async throws -> Submission {
        try await api.data(Endpoint(.get, "/submissions/\(id)", query: [URLQueryItem(name: "include", value: Self.submissionInclude)], auth: .required))
    }

    func updateSubmission(_ id: String, with patch: SubmissionPatch) async throws {
        try await api.send(Endpoint.json(.patch, "/submissions/\(id)", body: patch))
    }

    func withdrawSubmission(_ id: String) async throws {
        try await api.send(Endpoint(.delete, "/submissions/\(id)"))
    }
}
