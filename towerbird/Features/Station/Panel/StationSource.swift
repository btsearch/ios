import SwiftUI

enum StationSource: Hashable {
    case database, register
}

extension StationTarget {
    var source: StationSource {
        switch self {
        case .database, .estimated: .database
        case .register: .register
        }
    }
}

struct StationSourcePicker: View {
    @Binding var selection: StationSource
    let registerName: String

    var body: some View {
        Picker("Data source", selection: $selection) {
            Text("station-source-database", comment: "Short label for the community database in the station's source switch")
                .tag(StationSource.database)
            Text(verbatim: registerName)
                .tag(StationSource.register)
        }
        .pickerStyle(.segmented)
        .controlSize(.small)
        .fixedSize()
    }
}
