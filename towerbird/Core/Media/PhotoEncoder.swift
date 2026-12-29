import ImageIO
import UIKit
import UniformTypeIdentifiers

enum PhotoEncoder {
    struct Source: Sendable {
        let pixelWidth: Int
        let pixelHeight: Int
        let takenAt: Date?
    }

    private static let latestTakenAhead: TimeInterval = 14 * 3600
    // The server refuses a date later than its own clock
    private static let takenAtMargin: TimeInterval = 60

    static func source(of data: Data, now: Date = .now) -> Source? {
        guard let image = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return Source(pixelWidth: width, pixelHeight: height, takenAt: takenAt(in: properties, now: now))
    }

    static func takenAt(in properties: [CFString: Any], now: Date = .now) -> Date? {
        guard let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] else { return nil }
        let pairs = [
            (kCGImagePropertyExifDateTimeOriginal, kCGImagePropertyExifOffsetTimeOriginal),
            (kCGImagePropertyExifDateTimeDigitized, kCGImagePropertyExifOffsetTimeDigitized)
        ]
        for (dateKey, offsetKey) in pairs {
            guard let text = exif[dateKey] as? String, let date = exifDate(text, offset: exif[offsetKey] as? String) else { continue }
            guard date.timeIntervalSince(now) <= latestTakenAhead else { return nil }
            return min(date, latestTakenAt(now: now))
        }
        return nil
    }

    static func latestTakenAt(now: Date = .now) -> Date {
        now.addingTimeInterval(-takenAtMargin)
    }

    private static func exifDate(_ text: String, offset: String?) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = offset.flatMap(timeZone(fromOffset:)) ?? .current
        return formatter.date(from: text.trimmingCharacters(in: .whitespaces))
    }

    private static func timeZone(fromOffset offset: String) -> TimeZone? {
        let trimmed = offset.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.dropFirst().split(separator: ":")
        guard let sign = trimmed.first, sign == "+" || sign == "-",
              parts.count == 2, let hours = Int(parts[0]), let minutes = Int(parts[1]) else { return nil }
        let seconds = (hours * 3600 + minutes * 60) * (sign == "-" ? -1 : 1)
        return TimeZone(secondsFromGMT: seconds)
    }

    // Adding the image instead of its source leaves out EXIF and GPS
    static func jpegData(_ image: CGImage, quality: CGFloat) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    // JPEG has no transparency and would turn it black
    static func onWhite(_ image: CGImage) -> CGImage {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            return image
        default:
            break
        }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        context.setFillColor(UIColor.white.cgColor)
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage() ?? image
    }
}
