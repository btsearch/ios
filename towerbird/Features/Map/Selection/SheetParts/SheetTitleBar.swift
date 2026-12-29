import SwiftUI

struct SheetTitleBar<Title: View>: View {
    @ViewBuilder let title: () -> Title
    let close: () -> Void
    var back: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let back {
                SheetCircleButton.back(back)
            }
            title()
            Spacer(minLength: 0)
            SheetCircleButton.close(close)
        }
        .padding(.leading, back == nil ? 20 : 14)
        .padding(.trailing, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }
}
