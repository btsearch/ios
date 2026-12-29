import SwiftUI

enum SettingsRoute: Hashable {
    case settings, appearance, maps, server, about
}

struct SettingsPage: View {
    let route: SettingsRoute

    var body: some View {
        Group {
            switch route {
            case .settings: SettingsView()
            case .appearance: AppearanceSettingsView()
            case .maps: MapsSettingsView()
            case .server: ServerSettingsView()
            case .about: AboutView()
            }
        }
        .readableFormWidth()
    }
}
