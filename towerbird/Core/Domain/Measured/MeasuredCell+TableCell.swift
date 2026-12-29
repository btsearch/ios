import Foundation

extension MeasuredCell {
    var tableCell: Cell {
        Cell(
            id: id,
            rat: rat,
            bandId: bandId,
            sectorId: nil,
            cellType: nil,
            isConfirmed: nil,
            notes: remarks,
            plmns: nil,
            band: nil,
            createdAt: nil,
            updatedAt: nil,
            sightings: sightings,
            lac: lac,
            cid: cid,
            bsic: bsic,
            rnc: rnc,
            longCid: longCid,
            psc: psc,
            uarfcn: uarfcn,
            tac: tac,
            enbid: enbid,
            clid: clid,
            eci: eci,
            pci: pci,
            earfcn: earfcn,
            supportsIot: nil,
            mode: rat == .nr && nci != nil ? .sa : nil,
            gnbid: gnbid,
            gnbidLength: nil,
            nci: nci,
            arfcn: arfcn,
            supportsRedCap: nil
        )
    }

    private var remarks: String? {
        let all = [
            isBarred == true ? String(localized: "Barred", comment: "Remark on a cell: its system information keeps phones out") : nil,
            isAccessClosed == true ? String(localized: "Emergency calls only", comment: "Remark on a cell") : nil,
            isReservedForOperatorUse == true ? String(localized: "Reserved for the operator", comment: "Remark on a cell") : nil
        ].compactMap { $0 }
        return String.commaJoined(Array(all.prefix(1)) + all.dropFirst().map(\.localizedLowercase)).nonBlankValue
    }
}
