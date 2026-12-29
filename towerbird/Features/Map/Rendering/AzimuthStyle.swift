struct AzimuthStyle: Equatable, Sendable {
    let spread: Double
    let length: Double
    let showsLabels: Bool
}

extension AzimuthStyle {
    init(_ preferences: MapLayerPreferences) {
        self.init(spread: preferences.azimuthSpread, length: preferences.azimuthLength, showsLabels: preferences.showsAzimuthValues)
    }
}
