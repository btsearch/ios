import CoreLocation
import Foundation
import Testing
@testable import towerbird

@MainActor
struct CatalogTests {
    @Test
    func conventionsDecodeFromCountriesAndOperators() throws {
        let countries = #"""
        {"data":[{"code":"PL","isVisible":true,"tools":["clf"],"conventions":{"defaultGnbidLength":24,
         "sharedAreaCode":{"umts":true,"lte":true,"nr":false},"identifierPrefixes":{"networksId":"N!"}}},
         {"code":"XX"}]}
        """#
        let operators = #"""
        {"data":[{"id":4,"countryCode":"PL","name":"Play","primaryPlmn":"26006","plmns":[],"links":[],
         "conventions":{"gnbidLength":26,"identifierKinds":["networksId"],
          "lteSectorRule":{"clidStep":10,"sequenceStart":{"eciDigit":"tens","values":[1,4,7]},"maxSectors":4},
          "defaultEarfcns":[{"bandCode":"B20","earfcn":6300}],"nodeSpansSites":true}},
         {"id":5,"name":"Old","links":[],"conventions":{"gnbidLength":24,"identifierKinds":[],"lteSectorRule":null,"defaultEarfcns":[]}}]}
        """#

        let decodedCountries = try decoded(Page<Country>.self, countries).data
        #expect(decodedCountries.count == 2)
        #expect(decodedCountries[0].conventions == CountryConventions(
            defaultGnbidLength: 24,
            sharedAreaCode: CountryConventions.SharedAreaCode(umts: true, lte: true, nr: false),
            identifierPrefixes: ["networksId": "N!"]
        ))
        #expect(decodedCountries[1].conventions == nil)

        let decodedOperators = try decoded(Page<Operator>.self, operators).data
        let play = try #require(decodedOperators.first?.conventions)
        #expect(play.gnbidLength == 26)
        #expect(play.identifierKinds == ["networksId"])
        let rule = try #require(play.lteSectorRule)
        #expect(rule.clidStep == 10)
        #expect(rule.maxSectors == 4)
        #expect(rule.sequenceStart.eciDigitPlace == 10)
        #expect(rule.sequenceStart.values == [1, 4, 7])
        #expect(play.defaultEarfcns == [OperatorConventions.DefaultEarfcn(bandCode: "B20", earfcn: 6300)])
        #expect(decodedOperators[1].conventions?.lteSectorRule == nil)
    }

    @Test(arguments: [("ones", 1), ("tens", 10), ("hundreds", nil)] as [(String, Int?)])
    func aSequenceStartReadsItsEciDigit(_ digit: String, _ place: Int?) throws {
        let json = #"{"clidStep":1,"sequenceStart":{"eciDigit":""# + digit + #"","values":[0]},"maxSectors":3}"#
        let rule = try decoded(OperatorConventions.LteSectorRule.self, json)
        #expect(rule.sequenceStart.eciDigitPlace == place)
    }

    @Test
    func editConventionsTakeTheOperatorsThenTheCountrysThenTheDefaultGnbidLength() throws {
        let country = try decoded(Country.self, #"{"code":"PL","conventions":{"defaultGnbidLength":22,"sharedAreaCode":{"umts":false,"lte":true,"nr":true},"identifierPrefixes":{}}}"#)
        let play = try decoded(Operator.self, #"{"id":4,"countryCode":"PL","name":"Play","primaryPlmn":"26006","links":[],"conventions":{"gnbidLength":26,"identifierKinds":["networksId","unknownKind"],"lteSectorRule":null,"defaultEarfcns":[{"bandCode":"B20","earfcn":6300},{"bandCode":"B20","earfcn":6200}]}}"#)
        let plain = try decoded(Operator.self, #"{"id":5,"name":"Plain","links":[]}"#)

        let both = EditConventions(country: country, operator: play)
        #expect(both.gnbidLength == 26)
        #expect(both.identifierKinds == [.networksId])
        #expect(both.earfcnByBandCode == ["B20": 6300])
        #expect(both.primaryPlmn == "26006")
        #expect(EditConventions(country: country, operator: plain).gnbidLength == 22)
        #expect(EditConventions(country: nil, operator: nil).gnbidLength == EditConventions.defaultGnbidLength)

        #expect(!both.sharesAreaCode(.umts))
        #expect(both.sharesAreaCode(.lte))
        #expect(both.sharesAreaCode(.gsm))
        #expect(!both.sharesAreaCode(.cdma))
        #expect(EditConventions(country: nil, operator: nil).sharesAreaCode(.umts))
    }

    @Test
    func aCountryThatDoesNotSayTakesCellNetworksButNoHostsOrOwnerProposals() throws {
        let json = #"""
        {"data":[{"code":"PL","capabilities":{"official":true,"cellNetworks":false,"editableHostStations":false},
          "features":{"structureOwnerProposals":true,"psc":false,"bsic":true}},
         {"code":"GB","capabilities":{"cellNetworks":true,"editableHostStations":true},"features":{"structureOwnerProposals":false}},
         {"code":"DE","capabilities":{"official":false}}]}
        """#
        let countries = try decoded(Page<Country>.self, json).data
        func allowed(_ country: Country?) -> [Bool] {
            let conventions = EditConventions(country: country, operator: nil)
            return [conventions.allowsCellNetworks, conventions.allowsHostStations, conventions.allowsOwnerProposals]
        }

        #expect(allowed(countries[0]) == [false, false, true])
        #expect(allowed(countries[1]) == [true, true, false])
        #expect(allowed(countries[2]) == [true, false, false], "a copy from before the fields")
        #expect(allowed(nil) == [true, false, false], "an unknown country")
        #expect(countries[0].hasRegister)
        #expect(!countries[2].hasRegister)
    }

    @Test
    func operatorLinksDecode() throws {
        let json = #"{"data":[{"id":5,"name":"T-Mobile","links":[{"kind":"jvMember","operatorId":8},{"kind":"mvnoHost","operatorId":9}]},{"id":1,"name":"Plus","links":[]}]}"#
        let operators = try decoded(Page<Operator>.self, json).data
        #expect(operators[0].sharedNetworkIDs == [8])
        #expect(operators[1].sharedNetworkIDs.isEmpty)
    }

    @Test
    func operatorNetworkCodesDecode() throws {
        let json = #"{"data":[{"id":1,"name":"Plus","primaryPlmn":"26001","links":[],"plmns":[{"mcc":"260","mnc":"01","plmn":"26001","role":"primary"},{"mcc":"260","mnc":"11","plmn":"26011","role":"secondary"}]}]}"#
        let plus = try #require(try decoded(Page<Operator>.self, json).data.first)
        #expect(plus.allPlmns == ["26001", "26011"])
        let primaryOnly = try decoded(Operator.self, #"{"id":2,"name":"Play","primaryPlmn":"26006","links":[]}"#)
        #expect(primaryOnly.allPlmns == ["26006"])
    }

    @Test
    func countryViewsAcrossTheAntimeridianRunTheirEastEdgePast180() throws {
        let json = #"{"data":[{"code":"FJ","defaultView":{"west":177.0,"south":-21.0,"east":-178.0,"north":-12.0}}]}"#
        let fiji = try #require(try decoded(Page<Country>.self, json).data.first?.defaultView)
        #expect(fiji == BBox(west: 177, south: -21, east: -178, north: -12))
        #expect(fiji.unwrappedEast == 182)
        #expect(BBox.enclosing([fiji])?.east == 182)
        #expect(fiji.contains(CLLocationCoordinate2D(latitude: -17, longitude: 179.5)))
        #expect(fiji.contains(CLLocationCoordinate2D(latitude: -17, longitude: -179)))
        #expect(!fiji.contains(CLLocationCoordinate2D(latitude: -17, longitude: 170)))
    }

    @Test
    func theDiskCopyIsServedWithoutAsking() throws {
        let catalog = try makeCatalog([
            "countries": #"[{"code":"PL","isVisible":true}]"#,
            "operators": #"[{"id":1,"countryCode":"PL","brandId":1,"name":"Orange","links":[]}]"#,
            "bands": #"[{"id":4,"rat":"lte","name":"LTE 800","labelMhz":800}]"#,
        ])
        #expect(catalog.countries.map(\.code) == ["PL"])
        #expect(catalog.bands.map(\.id) == [4])
        #expect(catalog.isLoaded)
        #expect(catalog.country("PL")?.isVisible == true)
        #expect(catalog.operatorInfo(1)?.name == "Orange")
        #expect(catalog.band(4)?.labelMhz == 800)
        #expect(catalog.settings == nil)
    }

    @Test
    func aDiskCopyThisVersionCannotReadIsSkipped() throws {
        let catalog = try makeCatalog([
            "countries": #"[{"code":"PL"}]"#,
            "operators": #"[{"id":"not a number"}]"#,
        ])
        #expect(catalog.countries.map(\.code) == ["PL"])
        #expect(catalog.operators.isEmpty)
        #expect(!catalog.isLoaded)
    }

    @Test
    func networkCodesNameTheOneOperatorClaimingThem() throws {
        let catalog = try makeCatalog([
            "operators": #"""
            [
              {"id":1,"countryCode":"PL","name":"Orange","primaryPlmn":"26003","links":[]},
              {"id":2,"countryCode":"PL","name":"T-Mobile","primaryPlmn":"26002","plmns":[{"plmn":"26002"},{"plmn":"26034"}],"links":[{"kind":"jvMember","operatorId":8}]},
              {"id":4,"countryCode":"PL","name":"Orange Polska","primaryPlmn":"26003","links":[{"kind":"jvMember","operatorId":8}]},
              {"id":6,"countryCode":"CZ","name":"T-Mobile CZ","primaryPlmn":"23001","links":[{"kind":"jvMember","operatorId":8}]},
              {"id":5,"countryCode":"PL","name":"Play","primaryPlmn":"26006","links":[]}
            ]
            """#,
        ])
        #expect(catalog.operatorInfo(forPlmn: "26034")?.id == 2)
        #expect(catalog.operatorInfo(forPlmn: "26003") == nil, "two operators claim it")
        #expect(catalog.plmnName("26002") == "T-Mobile 26002")
        #expect(catalog.plmnName("26006") == "Play")
        #expect(catalog.plmnName("99999") == "99999")
        #expect(catalog.partner(ofOperatorID: 2)?.id == 4)
        #expect(catalog.partner(ofOperatorID: 5) == nil)
        #expect(catalog.partner(ofOperatorID: nil) == nil)
    }

    @Test
    func aCellListsTheNetworksBesidesTheOwnersMainCode() throws {
        let owner = try decoded(Operator.self, #"{"id":1,"name":"Orange","primaryPlmn":"26003","links":[]}"#)
        let cell = try decoded(Cell.self, #"{"id":1,"rat":"lte","plmns":["26003","26002","26034","26002"]}"#)
        #expect(cell.extraPlmns(besides: owner.primaryPlmn) == ["26002", "26034"])
        #expect(cell.extraPlmns(besides: nil) == ["26002", "26003", "26034"])
        #expect(try decoded(Cell.self, #"{"id":2,"rat":"lte"}"#).extraPlmns(besides: owner.primaryPlmn).isEmpty)
    }
}
