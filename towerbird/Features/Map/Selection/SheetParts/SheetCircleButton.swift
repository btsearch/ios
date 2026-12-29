import SwiftUI

struct SheetCircleButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let action: () -> Void

    static func close(_ action: @escaping () -> Void) -> SheetCircleButton {
        SheetCircleButton(title: "Close", systemImage: "xmark", action: action)
    }

    static func back(_ action: @escaping () -> Void) -> SheetCircleButton {
        SheetCircleButton(title: "Back", systemImage: "chevron.backward", action: action)
    }

    var body: some View {
        Button(title, systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .font(.body.weight(.semibold))
            .glassButtonStyle()
            .buttonBorderShape(.circle)
    }
}
