import SwiftUI

struct SettingsView: View {
    var body: some View {
        List {
            Section { PreferenceRows() }
            Section { ServerAndAboutRows() }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}
