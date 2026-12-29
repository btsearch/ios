import UIKit

enum CommentPhotoEncoder {
    struct Encoded: Sendable {
        let jpeg: Data
        let preview: UIImage
    }

    // Large photos can run past the proxy timeout after the comment is already saved
    private static let maxPixelSize: CGFloat = 2048
    private static let previewPixelSize: CGFloat = 240
    private static let qualities: [CGFloat] = [0.8, 0.65, 0.5, 0.35]

    static func encode(_ data: Data) async -> Encoded? {
        await Task.detached(priority: .userInitiated) { Self.encodeNow(data) }.value
    }

    private static func encodeNow(_ data: Data) -> Encoded? {
        guard let downsampled = CGImage.thumbnail(of: data, maxPixelSize: maxPixelSize) else { return nil }
        let image = PhotoEncoder.onWhite(downsampled)
        for quality in qualities {
            guard let jpeg = PhotoEncoder.jpegData(image, quality: quality) else { return nil }
            guard jpeg.count <= Comment.maxAttachmentBytes else { continue }
            guard let preview = CGImage.thumbnail(of: jpeg, maxPixelSize: previewPixelSize) else { return nil }
            return Encoded(jpeg: jpeg, preview: UIImage(cgImage: preview))
        }
        return nil
    }
}
