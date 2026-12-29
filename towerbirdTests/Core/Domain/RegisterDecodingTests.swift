import Foundation
import Testing
@testable import towerbird

struct RegisterDecodingTests {
    @Test
    func emfReportsKeepTheMeasurementDateAndEveryAntennaAzimuth() throws {
        let json = #"""
        {"data":{"report":{"url":"https://si2pem.gov.pl/r.pdf","measuredOn":"2025-03-12","laboratoryName":null},
         "antennas":[
           {"rowNumber":1,"pageNumber":3,"model":"AAU","manufacturer":" ","heightMeters":30,"azimuth":120.4,
            "totalEirpWatts":120.5,"bands":[
              {"label":"LTE1800","rat":"lte","frequencyMhz":1800,"eirpWatts":80,"tiltRange":{"min":-2,"max":8},"measuredTilt":4},
              {"label":null,"rat":null,"frequencyMhz":3600,"eirpWatts":null,"tiltRange":null,"measuredTilt":null}
            ]},
           {"rowNumber":2,"pageNumber":3,"model":null,"manufacturer":null,"heightMeters":null,"azimuth":null,
            "totalEirpWatts":null}
         ]}}
        """#
        let emf = try decoded(Envelope<EMFAntennaReport>.self, json).data

        #expect(APIDate.day(emf.report?.measuredOn) == APIDate.day("2025-03-12"))
        #expect(emf.report?.url == "https://si2pem.gov.pl/r.pdf")
        #expect(emf.antennas.map(\.azimuth) == [120.4, nil])
        let first = try #require(emf.antennas.first)
        #expect(first.model == "AAU")
        #expect(first.manufacturer == nil)
        #expect(first.heightMeters == 30)
        #expect(first.totalEirpWatts == 120.5)
        #expect(first.bands.map(\.frequencyMhz) == [1800, 3600])
        #expect(first.bands.first?.tiltRange == EMFAntennaReport.TiltRange(min: -2, max: 8))
        #expect(first.bands.first?.measuredTilt == 4)
        #expect(first.bands.first?.rat == .lte)
        #expect(first.bands.last?.rat == nil)
        let second = emf.antennas[1]
        #expect(second.heightMeters == 0)
        #expect(second.bands.isEmpty)
    }

    @Test
    func theLatestMeasurementIsTheNewestDatedMeasurementReport() throws {
        let json = #"""
        [{"kind":"measurement","url":"a","measuredOn":"2024-05-01"},
         {"kind":"filing","url":"b","registeredOn":"2026-01-01"},
         {"kind":"measurement","url":"c","publishedAt":"2025-02-03T10:00:00Z"},
         {"kind":"measurement","url":"d"},
         {"kind":"inspection","url":"e","measuredOn":"2027-01-01"}]
        """#
        let reports = try decoded([EMFReport].self, json)
        #expect(reports.latestMeasurement?.url == "c")
        #expect(reports[4].kind == .other)
        #expect(reports[3].date == nil)
        #expect(reports[0].date == APIDate.day("2024-05-01"))
        #expect([EMFReport]().latestMeasurement == nil)
    }

    @Test
    func onlyAMeasurementWithAnAntennaTableOpensAntennas() throws {
        let reports = try decoded([EMFReport].self, #"""
        [{"kind":"measurement","url":"a","hasAntennaTable":true},{"kind":"measurement","url":"b"},{"kind":"filing","url":"c","hasAntennaTable":true}]
        """#)
        #expect(reports.map(\.opensAntennas) == [true, false, false])
    }

    @Test
    func aBboxRowWithItsNullsAndABlankAddressDecodes() throws {
        let json = #"""
        {"data":[
          {"id":null,"siteId":null,"operatorId":null,"stationId":null,"status":"planned",
           "startsOn":null,"endsOn":null,"laboratory":null,
           "location":{"latitude":50.1,"longitude":19.9,"city":null,"address":" "},
           "regionId":7,"reportUrl":null}
        ],
        "paging":{"limit":1000,"nextCursor":null,"total":1}}
        """#
        let page = try decoded(Page<PlannedEMFMeasurement>.self, json)
        let measurement = try #require(page.data.first)

        #expect(measurement.stationId == nil)
        #expect(measurement.laboratory == nil)
        #expect(measurement.laboratoryText == nil)
        #expect(measurement.period == nil)
        #expect(page.paging?.total == 1)
        #expect(measurement.location.address == nil)
    }

    @Test
    func onlyASourceWithASitesLayerPublishesSites() throws {
        let json = #"""
        {"data":[
          {"key":"uke","countryCode":"PL","shortName":"UKE","authority":"Urząd Komunikacji Elektronicznej",
           "datasets":[{"id":1,"key":"bts","layer":"sites"}]},
          {"key":"uke-rl","countryCode":"PL","shortName":"UKE RL","authority":" ","datasets":[{"id":2,"key":"rl","layer":"microwaveLinks"}]}
        ]}
        """#
        let sources = try decoded(Envelope<[OfficialSource]>.self, json).data
        #expect(sources.map(\.publishesSites) == [true, false])
        #expect(sources.first?.shortName == "UKE")
        #expect(sources.last?.authority == nil)
    }

    @Test
    func aPermitSectorIsIndoorOnlyWhenItsAntennaTypeSaysSo() throws {
        let permit = try decoded(Permit.self, #"{"id":7,"sectors":[{"id":1,"antennaType":"outdoor"},{"id":2,"antennaType":"indoor"}]}"#)
        #expect(permit.sectors?.map(\.isIndoor) == [false, true])
    }

    @Test
    func permitLabelStatusAndCreatedAtDecode() throws {
        let json = #"""
        {"data":[{"id":7,"number":"1/2026","kind":"permit","expiresOn":null,"status":"approved",
          "createdAt":"2026-11-01T10:00:00Z",
          "label":{"rat":"gsm","labelMhz":900,"variant":"railway","name":"GSM-R 900"},
          "datasets":["permits"],"updatedAt":"2026-11-01T10:00:00Z","officialSiteId":3,"sourceKey":"uke"}],
         "paging":{"nextCursor":null}}
        """#
        let permit = try #require(try decoded(Page<Permit>.self, json).data.first)

        #expect(permit.label == Permit.Label(rat: .gsm, labelMhz: 900, variant: "railway", name: "GSM-R 900"))
        #expect(permit.label?.isRailway == true)
        #expect(permit.datasets == ["permits"])
        #expect(permit.kind == .permit)
        #expect(!permit.isInService)
        #expect(!permit.isExpired)
        #expect(permit.createdAt == Date(timeIntervalSince1970: 1_793_527_200))
    }

    @Test
    func aPermitKindOrStatusTheAppDoesNotKnowIsOtherAndStillInService() throws {
        let permit = try decoded(Permit.self, #"{"id":1,"kind":"lease","status":"revoked","expiresOn":"2001-01-01"}"#)
        #expect(permit.kind == .other)
        #expect(permit.status == .other)
        #expect(permit.isInService)
        #expect(permit.isExpired)
    }

    @Test
    func aSiteIsExpiredOnlyWhenEveryPermitIs() throws {
        func site(_ permits: String) throws -> OfficialSite {
            try decoded(OfficialSite.self, #"{"id":1,"permits":"# + permits + "}")
        }
        #expect(try site(#"[{"id":1,"expiresOn":"2001-01-01"},{"id":2,"expiresOn":"2002-01-01"}]"#).isExpired)
        #expect(try !site(#"[{"id":1,"expiresOn":"2001-01-01"},{"id":2,"expiresOn":null}]"#).isExpired)
        #expect(try !site("[]").isExpired)
    }

    @Test
    func aSitesDirectionsLeaveOutSectorsWithoutAnAzimuth() throws {
        let site = try decoded(OfficialSite.self, #"""
        {"id":1,"siteId":" ","sourceRef":"R-1","permits":[{"id":1,"sectors":[{"azimuth":120},{"azimuth":null}]},{"id":2,"sectors":[{"azimuth":120},{"azimuth":240}]}]}
        """#)
        #expect(site.directions.count == 2)
        #expect(site.code == "R-1")
    }
}
