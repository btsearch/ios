import Testing
@testable import towerbird

struct CellIdentityLimitsTests {
    @Test func theGnbidAndClidShareThirtySixBits() {
        #expect(CellIdentity.fits(gnbid: (1 << 24) - 1, length: 24))
        #expect(!CellIdentity.fits(gnbid: 1 << 24, length: 24))
        #expect(CellIdentity.fits(clid: 4095, gnbidLength: 24))
        #expect(!CellIdentity.fits(clid: 4096, gnbidLength: 24))
    }
}
