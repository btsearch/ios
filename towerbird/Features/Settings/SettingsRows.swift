import SwiftUI

struct PreferenceRows: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var settings = self.settings

        PickLink(route: .settings(.appearance)) {
            SettingsRow("Appearance", systemImage: "circle.lefthalf.filled", color: .indigo, value: settings.appearance.title)
        }
        PickLink(route: .settings(.maps)) {
            SettingsRow("Maps & Directions", systemImage: "map.fill", color: .green, value: settings.directionsApp.title)
        }
        Picker(selection: $settings.units) {
            ForEach(UnitSystem.allCases) { units in
                Text(units.title).tag(units)
            }
        } label: {
            SettingsLabel("Units", systemImage: "ruler.fill", color: .teal)
        }
        .pickerStyle(.menu)
        if Self.offersLanguageChoice {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                ExternalLinkLabel {
                    SettingsRow("Language", systemImage: "globe", color: .blue, value: Self.currentLanguage)
                }
            }
            .accessibilityHint("Opens towerbird in the Settings app.")
        }
    }

    // iOS shows this setting only once the app has a second language
    private static var offersLanguageChoice: Bool {
        Bundle.main.localizations.count(where: { $0 != "Base" }) > 1
    }

    private static var currentLanguage: String {
        let code = Bundle.main.appLanguageCode
        return Locale.current.localizedString(forLanguageCode: code)?.capitalized(with: .current) ?? code
    }
}

struct ServerAndAboutRows: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        PickLink(route: .settings(.server)) {
            SettingsRow("Server", systemImage: "server.rack", color: .orange, value: app.server.host)
        }
        PickLink(route: .settings(.about)) {
            SettingsRow("About", systemImage: "info", color: .gray, value: Bundle.main.versionTitle)
        }
    }
}

private struct SettingsRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let color: Color
    let value: String

    init(_ title: LocalizedStringKey, systemImage: String, color: Color, value: String) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.value = value
    }

    var body: some View {
        LabeledContent {
            Text(verbatim: value)
                .lineLimit(1)
                .foregroundStyle(Color.secondary)
        } label: {
            SettingsLabel(title, systemImage: systemImage, color: color)
        }
    }
}
