import SwiftUI

struct PhotoStationLine {
    let text: AttributedString
    let spokenText: String
}

struct PhotoCaption: View {
    let item: PhotoViewer.Item
    let stationLine: PhotoStationLine?

    static let shadeOpacity = 0.75

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let note = item.note {
                Text(verbatim: note)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
            }
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    AvatarView(url: item.author?.avatarURL, name: item.author?.shownName ?? item.author?.shownUsername ?? "?", size: 20)
                    Text(verbatim: authorLabel)
                        .fontWeight(.medium)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
                if let takenAt = item.takenAt {
                    dateLabel(Formatting.monthYear(takenAt), systemImage: "camera", spoken: String(localized: "Taken: \(Formatting.monthYear(takenAt))"))
                } else if let uploadedAt = item.uploadedAt {
                    dateLabel(Formatting.shortDate(uploadedAt), systemImage: "square.and.arrow.up", spoken: String(localized: "Uploaded: \(Formatting.shortDate(uploadedAt))"))
                }
                if item.isMain {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityHidden(true)
                        Text("Main photo")
                    }
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize()
                }
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.6))
            if let stationLine {
                Text(stationLine.text)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .accessibilityLabel(stationLine.spokenText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 48)
        .padding(.bottom, 12)
        .background {
            LinearGradient(colors: [.clear, .black.opacity(Self.shadeOpacity)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private var authorLabel: String {
        item.author?.handle ?? UserRef.deletedAccountName
    }

    private func dateLabel(_ value: String, systemImage: String, spoken: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: systemImage)
            Text(verbatim: value)
                .monospacedDigit()
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
