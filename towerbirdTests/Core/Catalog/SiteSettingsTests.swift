import Foundation
import Testing
@testable import towerbird

@MainActor
struct SiteSettingsTests {
    private static func settings(_ json: String) throws -> SiteSettings {
        try decoded(Envelope<SiteSettings>.self, json).data
    }

    @Test(arguments: [
        ("warning", SiteSettings.Announcement.Kind.warning),
        ("error", .error),
        ("info", .info),
        ("danger", .info),
        ("critical", .info),
        ("something-new", .info),
    ] as [(String, SiteSettings.Announcement.Kind)])
    func announcementKindFollowsTheServerType(_ type: String, _ kind: SiteSettings.Announcement.Kind) throws {
        let settings = try Self.settings(#"{"data":{"isMaintenanceMode":false,"announcement":{"isEnabled":true,"type":""# + type + #"","message":"a"}}}"#)
        #expect(settings.announcement?.kind == kind)
    }

    @Test
    func anAnnouncementWithoutATypeIsInfo() throws {
        let settings = try Self.settings(#"{"data":{"isMaintenanceMode":true,"announcement":{"isEnabled":true,"type":null,"message":"a"}}}"#)
        #expect(settings.isMaintenanceMode)
        #expect(settings.announcement?.kind == .info)
    }

    @Test
    func featuresAreOfferedUnlessTurnedOffOrTheirRouteIsClosed() throws {
        let open = try Self.settings(#"{"data":{"isMaintenanceMode":false,"features":{"lists":false}}}"#)
        #expect(!open.offers(.lists, signedIn: true))
        #expect(open.offers(.comments, signedIn: false))
        #expect(open.offers(.submissions, signedIn: false))

        let gated = try Self.settings(#"""
        {"data":{"isMaintenanceMode":false,"isSignInRequired":true,
          "access":{"openRoutes":["/api/v2/stations"],"disabledRoutes":["/api/v2/submissions"]}}}
        """#)
        #expect(!gated.offers(.submissions, signedIn: true))
        #expect(gated.offers(.comments, signedIn: false), "an open route's prefix covers its subroutes")
        #expect(!gated.offers(.lists, signedIn: false))
        #expect(gated.offers(.lists, signedIn: true))
    }
}
