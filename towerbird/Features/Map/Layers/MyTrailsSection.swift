import SwiftUI

struct MyTrailsSection: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let observed = app.mapStore.observed
        let layers = observed.layers
        if layers.offersOwnData, layers.preferences.showsTrails {
            let note = unavailableNote
            Section {
                Toggle(isOn: Binding(get: { layers.isMyTrailsOn }, set: { observed.setMyTrailsShown($0) })) {
                    Text("My trails")
                    Text("Stops and trip ends included. Only you can see your trails.")
                }
                .disabled(note != nil)
            } header: {
                Text("Trails")
            } footer: {
                if let note {
                    Text(note)
                } else if layers.showsRefusedNote {
                    Text(ObservedLayers.ownDataUnavailableNote)
                }
            }
        }
    }

    private var unavailableNote: LocalizedStringResource? {
        let observed = app.mapStore.observed
        if observed.layers.observations == .off { return ObservedLayers.measurementsOffNote }
        if observed.trails.privateCountries == .all { return ObservedLayers.privateCountriesNote }
        return nil
    }
}
