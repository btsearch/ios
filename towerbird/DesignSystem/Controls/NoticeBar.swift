import SwiftUI

struct NoticeBar<Actions: View>: View {
    let message: String
    let duration: Duration
    let onExpire: () -> Void
    @ViewBuilder let actions: Actions

    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    var body: some View {
        HStack(spacing: 12) {
            Text(message)
                .font(.subheadline.weight(.medium))
            Spacer(minLength: 8)
            actions
                .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glassBackground(in: .capsule)
        .padding(.horizontal, 12)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .task {
            AccessibilityNotification.Announcement(message).post()
            guard !isVoiceOverOn else { return }
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            onExpire()
        }
    }
}
