import Testing
@testable import towerbird

@Suite @MainActor
struct CellDraftTests {
    private let draft = StationDraft(newStationWith: EditConventions(country: nil, operator: nil), operatorID: nil)

    @Test func anLteIdentityNeedsBothItsParts() {
        var lte = CellDraft(rat: .lte, mode: nil, values: [.enbid: "318406", .clid: "21"])
        #expect(draft.derivedIdentity(of: lte)?.value == 318_406 * 256 + 21)

        lte.values[.clid] = ""
        #expect(draft.derivedIdentity(of: lte) == nil)
    }

    @Test func anNrIdentityTakesItsOwnLengthOrTheConventionsOne() {
        var nr = CellDraft(rat: .nr, mode: .sa, values: [.gnbid: "1000", .clid: "5", .gnbidLength: "22"])
        #expect(draft.derivedIdentity(of: nr)?.value == (1000 << 14) | 5)

        nr.values[.gnbidLength] = ""
        #expect(draft.derivedIdentity(of: nr)?.value == (1000 << 12) | 5)

        nr.mode = .nsa
        #expect(draft.derivedIdentity(of: nr) == nil)
    }

    @Test(arguments: ["", "0"])
    func aCellIDIsRequiredOnlyWithItsNode(unknownNode: String) {
        let cell = CellDraft(rat: .lte, mode: nil, values: [.enbid: "318406", .tac: " "])
        #expect(cell.requiredFields == [.tac, .clid])

        var blank = cell
        blank.values[.enbid] = unknownNode
        #expect(blank.requiredFields == [.tac])
    }

    @Test func anNsaCellHasOnlyItsPciAndChannelAndNoFlag() {
        var nsa = CellDraft(rat: .nr, mode: .sa, isFlagOn: true)
        #expect(nsa.sentFlag)

        nsa.mode = .nsa
        #expect(nsa.schema(nil).fields == [.pci, .arfcn])
        #expect(!nsa.sentFlag)
        #expect(nsa.requiredFields.isEmpty)
    }

    @Test func aCodeIsCollectedOnlyWhenTheCountrySwitchesItOn() {
        let off = EditFixtures.decode(Country.Features.self, ["psc": false, "bsic": false])
        let on = EditFixtures.decode(Country.Features.self, ["psc": true, "bsic": true])
        let onlyBsic = EditFixtures.decode(Country.Features.self, ["psc": false, "bsic": true])
        let unsaid = EditFixtures.decode(Country.Features.self, ["structureOwnerProposals": true])
        #expect(!CellSchema(rat: .umts, mode: nil, features: off).fields.contains(.psc))
        #expect(!CellSchema(rat: .gsm, mode: nil, features: off).fields.contains(.bsic))
        #expect(CellSchema(rat: .umts, mode: nil, features: on).fields.contains(.psc))
        #expect(CellSchema(rat: .gsm, mode: nil, features: on).fields.contains(.bsic))
        #expect(!CellSchema(rat: .umts, mode: nil, features: onlyBsic).fields.contains(.psc))
        #expect(CellSchema(rat: .gsm, mode: nil, features: onlyBsic).fields.contains(.bsic))
        #expect(!CellSchema(rat: .umts, mode: nil, features: unsaid).fields.contains(.psc))
        #expect(!CellSchema(rat: .gsm, mode: nil, features: nil).fields.contains(.bsic))
    }
}
