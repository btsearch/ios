import Testing
@testable import towerbird

struct LinkFormatTests {
    @Test(arguments: [(800, "800 MHz"), (1000, "1 GHz"), (18_000, "18 GHz")] as [(Double, String)])
    func frequenciesSwitchToGigahertzFromOneThousand(mhz: Double, text: String) {
        #expect(LinkFormat.frequency(mhz) == text)
    }
}
