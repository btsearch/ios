import SwiftUI

struct KeptFormBar: View {
    let keeper: FormKeeper
    let onStartOver: () -> Void

    private static let noticeTime: Duration = .seconds(10)

    var body: some View {
        if keeper.showsRestoredNotice {
            NoticeBar(message: String(localized: "Unsent changes restored"), duration: Self.noticeTime, onExpire: keeper.hideRestoredNotice) {
                Button("Start Over", action: onStartOver)
                Button("Close", systemImage: "xmark", action: keeper.hideRestoredNotice)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
