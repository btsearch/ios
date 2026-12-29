import CryptoKit
import Foundation
import Testing
@testable import towerbird

struct PKCETests {
    private static let urlSafe = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    @Test
    func theChallengeIsTheVerifiersSHA256() {
        let pkce = PKCE()
        #expect(pkce.challenge == Data(SHA256.hash(data: Data(pkce.verifier.utf8))).base64URLEncodedString())
    }

    @Test
    func verifierStateAndChallengeAreURLSafeAndLongEnough() {
        let pkce = PKCE()
        #expect(pkce.verifier.count == 43)
        #expect(pkce.challenge.count == 43)
        #expect(pkce.state.count == 22)
        for value in [pkce.verifier, pkce.challenge, pkce.state] {
            #expect(value.allSatisfy(Self.urlSafe.contains), "\(value)")
        }
    }

    @Test
    func everySignInGetsItsOwnSecrets() {
        let first = PKCE()
        let second = PKCE()
        #expect(first.verifier != second.verifier)
        #expect(first.state != second.state)
    }

    @Test
    func base64URLDropsPaddingAndSwapsUnsafeCharacters() {
        #expect(Data([0xfb, 0xff]).base64URLEncodedString() == "-_8")
        #expect(Data("a".utf8).base64URLEncodedString() == "YQ")
        #expect(Data().base64URLEncodedString().isEmpty)
    }
}
