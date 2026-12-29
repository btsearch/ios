protocol RadioIdentity {
    var rat: Rat { get }
    var lac: Int? { get }
    var cid: Int? { get }
    var bsic: Int? { get }
    var rnc: Int? { get }
    var psc: Int? { get }
    var uarfcn: Int? { get }
    var tac: Int? { get }
    var enbid: Int? { get }
    var clid: Int? { get }
    var pci: Int? { get }
    var earfcn: Int? { get }
    var gnbid: Int? { get }
    var gnbidLength: Int? { get }
    var arfcn: Int? { get }
}

extension RadioIdentity {
    var physicalID: Int? { value(for: rat.physicalIDField) }

    var radioChannel: RadioChannel? { RadioChannel(rat: rat, earfcn: earfcn, arfcn: arfcn) }

    func value(for field: CellField) -> Int? {
        switch field {
        case .lac: lac
        case .cid: cid
        case .bsic: bsic
        case .rnc: rnc
        case .psc: psc
        case .uarfcn: uarfcn
        case .tac: tac
        case .enbid: enbid
        case .clid: clid
        case .pci: pci
        case .earfcn: earfcn
        case .gnbid: gnbid
        case .gnbidLength: gnbidLength
        case .arfcn: arfcn
        }
    }
}
