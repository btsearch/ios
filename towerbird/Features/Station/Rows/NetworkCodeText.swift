import SwiftUI

struct NetworkCodeText: View {
    let code: String

    var body: some View {
        Text(verbatim: code)
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .speechSpellsOutCharacters()
    }
}
