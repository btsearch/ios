import CoreLocation
import Testing
@testable import towerbird

@MainActor
struct MeasureSessionTests {
    private let start = CLLocationCoordinate2D(latitude: 50.25, longitude: 19.0)
    private let target = CLLocationCoordinate2D(latitude: 50.26, longitude: 19.0)

    @Test
    func theLastSavedReadingShowsOnlyWhileNothingIsMeasured() throws {
        let session = MeasureSession()
        session.start(at: start)
        session.target = target
        session.save()
        let saved = try #require(session.currentReading)
        #expect(!session.isActive)
        #expect(saved.reference.isSame(as: start))
        #expect(saved.target.isSame(as: target))

        session.start(at: target)
        #expect(session.currentReading == nil)

        session.clear()
        #expect(session.currentReading?.target.isSame(as: target) == true)
    }

    @Test
    func aMeasurementWithoutATargetIsNotSavedAndGoesOn() {
        let session = MeasureSession()
        session.start(at: start)
        session.save()

        #expect(session.saved.isEmpty)
        #expect(session.isActive)
    }
}
