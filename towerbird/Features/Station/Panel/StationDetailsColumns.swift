import SwiftUI

struct StationDetailsColumns<Overview: View, Cells: View>: View {
    let sections: [CellSection]
    let isWide: Bool
    @ViewBuilder let overview: () -> Overview
    @ViewBuilder let cells: ([CellSection]) -> Cells

    var body: some View {
        if isWide {
            let leftCount = sections.count > 1 ? 1 : 0
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 22) {
                    overview()
                    if leftCount > 0 { cells(Array(sections.prefix(leftCount))) }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                VStack(spacing: 22) {
                    cells(Array(sections.dropFirst(leftCount)))
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        } else {
            overview()
            cells(sections)
        }
    }
}
