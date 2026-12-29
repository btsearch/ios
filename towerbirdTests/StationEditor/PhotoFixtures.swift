import Foundation
@testable import towerbird

enum PhotoFixtures {
    static func stored() throws -> PhotoDraft.NewPhoto {
        let id = UUID()
        let photo = PhotoDraft.NewPhoto(id: id, fileName: "photo-\(id.uuidString).jpg")
        try FileManager.default.createDirectory(at: SubmissionPhotoFiles.folder, withIntermediateDirectories: true)
        try Data("jpeg".utf8).write(to: photo.file)
        return photo
    }

    static func uploadedJSON(_ id: String, isMain: Bool = false) -> EditJSON {
        ["id": id, "urls": ["thumb": "/\(id)-thumb.jpg", "display": "/\(id).jpg"], "isMain": isMain]
    }

    static func answer(_ ids: String...) -> String {
        String(decoding: EditFixtures.data(["data": ids.map { uploadedJSON($0) }]), as: UTF8.self)
    }

    static func uploaded(_ id: String, isMain: Bool = false) -> SubmissionPhoto {
        EditFixtures.decode(SubmissionPhoto.self, uploadedJSON(id, isMain: isMain))
    }

    static func atLocation(_ id: String, onStation stationID: Int? = nil, isMain: Bool = false) -> Photo {
        var json = uploadedJSON(id)
        if let stationID { json["selections"] = [["stationId": stationID, "isMain": isMain] as EditJSON] }
        return EditFixtures.decode(Photo.self, json)
    }
}
