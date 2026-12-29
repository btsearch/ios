import Foundation
import Testing
@testable import towerbird

@MainActor
struct FieldTextTests {
    private let catalog: Catalog

    init() throws {
        catalog = try StationTestFixtures.catalog()
    }

    private func value(_ field: String, _ json: JSONValue?) -> String? {
        FieldText.value(field, json, catalog: catalog)
    }

    @Test func idsReadThroughTheCatalog() {
        #expect(value("bandId", .number(1)) == "800 B20")
        #expect(value("operatorId", .number(6)) == "Orange")
        #expect(value("regionId", .number(12)) == "Śląskie")
        #expect(value("hostStationId", .number(77)) == "#77")
    }

    @Test func aStructureOwnerNotLoadedReadsAsItsNumber() {
        #expect(value("structureOwner", .number(7)) == "#7")
    }

    @Test func aMissingBandIsAnUnknownBandAndOtherNullsAreNothing() {
        #expect(value("bandId", .null) == FieldText.band(nil, catalog: catalog))
        #expect(value("notes", .null) == nil)
        #expect(value("notes", nil) == nil)
        #expect(value("notes", .string("")) == .missingValue)
    }

    @Test func azimuthsListEachDirectionWithOmniForNull() {
        #expect(value("azimuths", .array([.number(120), .null])) == "120°, \(Azimuth.omni.title)")
        #expect(value("azimuths", .array([])) == .missingValue)
        #expect(value("sector", .object(["azimuth": .number(240)])) == "240°")
    }

    @Test func extraNetworksReadAsTheirNames() {
        #expect(value("extraPlmns", .array([.string("26003"), .string("26006")])) == "Orange, Play")
        #expect(value("extraPlmns", .array([])) == .missingValue)
    }

    @Test func knownCodesReadAsTheirTitles() {
        #expect(value("status", .string("inactive")) == StationStatus.inactive.title)
        #expect(value("structureType", .string("latticeTower")) == StructureType(rawValue: "latticeTower").title)
        #expect(value("structureType", .string("spaceElevator")) == "spaceElevator")
        #expect(value("rat", .string("lte")) == "LTE")
    }

    @Test func aLocationReadsAsItsPlaceElseItsNumber() {
        #expect(value("location", .object(["id": .number(5), "city": .string("Katowice"), "address": .string("ul. Francuska 101")])) == "Katowice, ul. Francuska 101")
        #expect(value("location", .object(["id": .number(5), "city": .string("")])) == "#5")
    }

    @Test func unknownFieldsGetWordsForALabel() {
        #expect(FieldText.label(for: "structureColor") == "Structure color")
        #expect(FieldText.label(for: "pci") == "PCI")
    }
}
