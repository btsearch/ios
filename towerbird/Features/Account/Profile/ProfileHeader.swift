import SwiftUI

struct ProfileHeader: View {
    let profile: UserProfile
    let isOwner: Bool
    let settingsURL: URL
    let showComments: () -> Void
    let showHunters: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            UserIdentityView(UserIdentity(profile), avatarSize: 72) {
                if let joined = profile.createdAt {
                    Text("Member since \(joined.formatted(date: .long, time: .omitted))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if isOwner {
                Link(destination: settingsURL) {
                    Label("Edit Profile", systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .glassButtonStyle()
                .controlSize(.large)
            }

            if !chips.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(chips, id: \.systemImage) { chip in
                        chipView(chip)
                    }
                }
            }

            if isOwner, profile.isPrivate {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your profile is private. Others only see your photo, username and the date you joined.")
                            .font(.footnote)
                        Link("Change Visibility", destination: settingsURL)
                            .font(.footnote.weight(.semibold))
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .background {
            RoleWashBackground(role: profile.role)
                .clipShape(.card)
        }
        .padding(.horizontal, 16)
    }

    private struct Chip {
        let title: LocalizedStringKey
        let systemImage: String
        let isWarning: Bool
        let action: (() -> Void)?
    }

    private var chips: [Chip] {
        var chips: [Chip] = []
        if profile.isPrivate {
            chips.append(Chip(title: "Private profile", systemImage: "lock.fill", isWarning: true, action: nil))
        }
        if let total = profile.comments?.total, total > 0 {
            chips.append(Chip(title: "\(total) comments", systemImage: "text.bubble", isWarning: false, action: showComments))
        }
        if profile.hunterRegionIds?.isEmpty == false {
            chips.append(Chip(title: "BTS hunter", systemImage: "dot.radiowaves.left.and.right", isWarning: false, action: showHunters))
        }
        return chips
    }

    @ViewBuilder
    private func chipView(_ chip: Chip) -> some View {
        let label = Label(chip.title, systemImage: chip.systemImage)
            .font(.footnote.weight(.medium))
            .foregroundStyle(chip.isWarning ? Color.orange : Color.primary)
            .padding(.horizontal, 10)
            .frame(minHeight: 30)
            .background(chip.isWarning ? Color.orange.opacity(0.1) : Color(uiColor: .tertiarySystemFill), in: .capsule)
        if let action = chip.action {
            Button(action: action) { label }
                .buttonStyle(.plain)
        } else {
            label
        }
    }
}
