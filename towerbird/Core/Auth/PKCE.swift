import CryptoKit
import Foundation

struct PKCE: Sendable {
    let verifier: String
    let challenge: String
    let state: String

    init() {
        verifier = Self.randomURLSafeString(byteCount: 32)
        challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncodedString()
        state = Self.randomURLSafeString(byteCount: 16)
    }

    private static func randomURLSafeString(byteCount: Int) -> String {
        Data((0..<byteCount).map { _ in UInt8.random(in: .min ... .max) }).base64URLEncodedString()
    }
}

extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
