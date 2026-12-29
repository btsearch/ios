import Foundation

extension TowerbirdService {
    func submissionPhotos(_ submissionID: String) async throws -> [SubmissionPhoto] {
        try await api.data(Endpoint(.get, "/submissions/\(submissionID)/photos", auth: .required))
    }

    // One photo per request fits the proxy's body limit, and the text fields must come first
    func uploadSubmissionPhoto(_ submissionID: String, file: URL, note: String?, takenAt: Date?, isMain: Bool, idempotencyKey: String) async throws -> [SubmissionPhoto] {
        let jpeg = try Data(contentsOf: file)
        var form = MultipartForm()
        form.add("notes", value: note ?? "")
        form.add("takenAts", value: takenAt.map(APIDate.string) ?? "")
        form.add("isMains", value: isMain ? "true" : "false")
        form.add("files", file: jpeg, filename: file.lastPathComponent, type: "image/jpeg")
        let body = form.finish()
        return try await api.data(Endpoint(.post, "/submissions/\(submissionID)/photos", body: body, contentType: form.contentType, idempotency: .key(idempotencyKey), wait: .upload))
    }

    func updateSubmissionPhoto(_ submissionID: String, photoID: String, with edit: SubmissionPhotoEdit) async throws {
        try await api.send(Endpoint.json(.patch, "/submissions/\(submissionID)/photos/\(photoID)", body: edit))
    }

    func deleteSubmissionPhoto(_ submissionID: String, photoID: String) async throws {
        try await api.send(Endpoint(.delete, "/submissions/\(submissionID)/photos/\(photoID)"))
    }
}
