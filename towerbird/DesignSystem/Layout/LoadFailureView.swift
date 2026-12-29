import SwiftUI

struct LoadFailureView: View {
    let title: LocalizedStringKey
    let systemImage: String
    let message: String
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        } actions: {
            Button("Try Again", action: retry)
        }
    }
}
