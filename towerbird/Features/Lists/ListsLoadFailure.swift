import SwiftUI

struct ListsLoadFailure: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        LoadFailureView(title: "Couldn't Load Your Lists", systemImage: "list.star", message: message, retry: retry)
    }
}
