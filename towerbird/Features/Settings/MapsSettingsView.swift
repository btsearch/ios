import SwiftUI

struct MapsSettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = self.settings

        Form {
            Section {
                Picker("Coordinates", selection: $settings.coordinateFormat) {
                    ForEach(CoordinateFormat.allCases) { format in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(format.title)
                            Text(verbatim: format.example)
                                .font(.footnote)
                                .monospacedDigit()
                                .foregroundStyle(Color.secondary)
                        }
                        .tag(format)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Coordinates")
            } footer: {
                Text("Coordinates are copied in decimal degrees, so they paste anywhere, unless you choose another format when copying.")
            }

            Section {
                Picker("Directions", selection: $settings.directionsApp) {
                    ForEach(DirectionsApp.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Directions")
            } footer: {
                Text("Directions from a station or location open in the app you choose. Google Maps and Waze use their apps when they're installed.")
            }
        }
        .navigationTitle("Maps & Directions")
        .navigationBarTitleDisplayMode(.inline)
    }
}
