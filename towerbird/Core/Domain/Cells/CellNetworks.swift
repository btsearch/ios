import Foundation

// Stored and sent lists include the owner's main network, the extra list doesn't
enum CellNetworks {
    static func extra(_ plmns: [String], besides ownerPlmn: String?) -> [String] {
        Set(plmns).subtracting([ownerPlmn].compactMap { $0 }).sorted()
    }

    static func sent(extra: [String], ownerPlmn: String?) -> [String] {
        [ownerPlmn].compactMap { $0 } + extra.sorted()
    }
}

extension Cell {
    func extraPlmns(besides ownerPlmn: String?) -> [String] {
        CellNetworks.extra(plmns ?? [], besides: ownerPlmn)
    }
}
