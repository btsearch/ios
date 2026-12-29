import UIKit

struct PreparedSubmissionPhoto: Sendable {
    let file: URL
    let takenAt: Date?
}

enum SubmissionPhotoFiles {
    private static let maxPixelSize: CGFloat = 4096
    private static let quality: CGFloat = 0.8
    // A PNG decodes in full before it's downsampled, so this limits memory
    private static let maxSourcePixels = 120_000_000
    private static let namePrefix = "photo-"
    private static let nameSuffix = ".jpg"

    // Saved forms point to these, so not in the temporary folder
    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "submission-photos", directoryHint: .isDirectory)
    }

    static func url(named name: String) -> URL {
        folder.appending(path: name)
    }

    static func exists(named name: String) -> Bool {
        guard name.hasPrefix(namePrefix), name.hasSuffix(nameSuffix), !name.contains("/") else { return false }
        return FileManager.default.fileExists(atPath: url(named: name).path(percentEncoded: false))
    }

    static func prepare(_ data: Data) async -> Result<PreparedSubmissionPhoto, SubmissionPhotoProblem> {
        await Task.detached(priority: .userInitiated) {
            guard let source = PhotoEncoder.source(of: data) else { return .failure(.unreadable) }
            guard source.pixelWidth * source.pixelHeight <= maxSourcePixels else { return .failure(.resolutionTooHigh) }
            let longSide = CGFloat(max(source.pixelWidth, source.pixelHeight))
            guard let image = CGImage.thumbnail(of: data, maxPixelSize: min(maxPixelSize, longSide)) else { return .failure(.unreadable) }
            return store(PhotoEncoder.onWhite(image), takenAt: source.takenAt)
        }.value
    }

    static func prepare(captured image: UIImage, takenAt: Date) async -> Result<PreparedSubmissionPhoto, SubmissionPhotoProblem> {
        await Task.detached(priority: .userInitiated) {
            let longSide = max(image.size.width, image.size.height) * image.scale
            let scale = min(1, maxPixelSize / max(longSide, 1)) * image.scale
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            format.opaque = true
            let drawn = UIGraphicsImageRenderer(size: image.size, format: format).image { context in
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: image.size))
                image.draw(at: .zero)
            }
            guard let cgImage = drawn.cgImage else { return .failure(.unreadable) }
            return store(cgImage, takenAt: takenAt)
        }.value
    }

    private static func store(_ image: CGImage, takenAt: Date?) -> Result<PreparedSubmissionPhoto, SubmissionPhotoProblem> {
        guard SubmissionPhotoLimits.isLargeEnough(width: image.width, height: image.height) else { return .failure(.tooSmall) }
        guard let jpeg = PhotoEncoder.jpegData(image, quality: quality) else { return .failure(.unreadable) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            folder.excludeFromBackup()
            let file = url(named: namePrefix + UUID().uuidString + nameSuffix)
            try jpeg.write(to: file, options: .atomic)
            return .success(PreparedSubmissionPhoto(file: file, takenAt: takenAt))
        } catch {
            return .failure(.notSaved)
        }
    }

    static func remove(_ file: URL) {
        try? FileManager.default.removeItem(at: file)
    }

    static func removeUnnamed(in folder: URL, keeping names: Set<String>, createdBefore date: Date) {
        let manager = FileManager.default
        let photos = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        for photo in photos where !names.contains(photo.lastPathComponent) {
            let created = (try? photo.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
            if created < date { try? manager.removeItem(at: photo) }
        }
    }
}
