import Foundation
import Testing
@testable import towerbird

struct BandLabelTests {
    @Test
    func aBandWithoutDetailsReadsTheSameEverywhere() {
        let label = BandLabel(rat: .lte, band: nil)
        #expect(label.label == String(localized: "Unknown band"))
        #expect(label.code == nil)
    }

    @Test
    func eachBandIsListedOnceInTechnologyAndFrequencyOrder() throws {
        let b20 = try decoded(Band.self, #"{"id":1,"rat":"lte","number":20,"name":"B20","labelMhz":800}"#)
        let b3 = try decoded(Band.self, #"{"id":2,"rat":"lte","number":3,"name":"B3","labelMhz":1800}"#)
        let n78 = try decoded(Band.self, #"{"id":3,"rat":"nr","number":78,"name":"n78","labelMhz":3500}"#)
        let labels = BandLabel.distinct(in: [(.lte, b3), (.lte, b20), (.nr, n78), (.lte, b3), (.gsm, nil)])
        #expect(labels.map(\.code) == ["n78", "B20", "B3", nil])
    }
}
