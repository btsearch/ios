import Foundation

enum SubmissionPhotoProblem: Error, Sendable {
    case tooLarge, resolutionTooHigh, tooSmall, unreadable, notSaved

    var message: String {
        switch self {
        case .tooLarge: String(localized: "This photo is too large (max \(SubmissionPhotoLimits.maxMegabytes) MB).")
        case .resolutionTooHigh: String(localized: "This photo's resolution is too high. Choose a smaller one.")
        case .tooSmall: SubmissionPhotoMessages.tooSmall
        case .unreadable: String(localized: "Couldn't open this photo.")
        case .notSaved: String(localized: "Couldn't save this photo. Check the free space on your device.")
        }
    }
}

enum SubmissionPhotoMessages {
    static var tooSmall: String {
        String(localized: "This photo is too small or too narrow. Use one at least \(SubmissionPhotoLimits.minLongSide) x \(SubmissionPhotoLimits.minShortSide) px.")
    }

    static var tooMany: String {
        String(localized: "A submission can have up to \(SubmissionPhotoLimits.maxPhotos) photos.")
    }

    static func reason(for error: Error) -> String {
        guard case let .http(status, code, message)? = error as? APIError else { return error.localizedDescription }
        switch code {
        case "PHOTO_TOO_SMALL": return tooSmall
        case "PHOTO_TOO_BLURRY": return String(localized: "This photo is too blurry. Use a sharper one.")
        case "FEATURE_DISABLED" where status == 403: return String(localized: "Photo uploads are turned off right now.")
        default: break
        }
        if isTooLarge(status: status, text: message.text) { return SubmissionPhotoProblem.tooLarge.message }
        if message.text?.hasSuffix("photos per submission") == true { return tooMany }
        return error.localizedDescription
    }

    static func refusesPhoto(_ error: Error) -> Bool {
        guard case let .http(status, code, message)? = error as? APIError else { return false }
        return code == "PHOTO_TOO_SMALL" || code == "PHOTO_TOO_BLURRY" || isTooLarge(status: status, text: message.text)
    }

    // Size errors have no code, and a proxy may answer 413 by itself
    private static func isTooLarge(status: Int, text: String?) -> Bool {
        status == 413 || text?.hasPrefix("File too large") == true
    }
}
