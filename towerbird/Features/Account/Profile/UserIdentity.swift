import SwiftUI

struct UserIdentity: Hashable {
    let avatarURL: URL?
    let name: String?
    let username: String?
    let role: String?
    private let placeholder: String

    init(_ me: Me?) {
        avatarURL = me?.avatarURL
        name = me?.name
        username = me?.username
        role = me?.role
        placeholder = String(localized: "Your account")
    }

    init(_ profile: UserProfile) {
        avatarURL = profile.avatarURL
        name = profile.name
        username = profile.username
        role = profile.role
        placeholder = String(localized: "User")
    }

    var handle: String? { username.map { "@\($0)" } }

    var title: String { name ?? handle ?? placeholder }

    var subtitle: String? { name == nil ? nil : handle }

    var avatarName: String { name ?? username ?? "?" }
}

struct UserIdentityView<Details: View>: View {
    let identity: UserIdentity
    let avatarSize: CGFloat
    let axis: Axis
    let details: Details

    init(_ identity: UserIdentity, avatarSize: CGFloat, axis: Axis = .horizontal, @ViewBuilder details: () -> Details) {
        self.identity = identity
        self.avatarSize = avatarSize
        self.axis = axis
        self.details = details()
    }

    var body: some View {
        if axis == .horizontal {
            HStack(spacing: 14) {
                avatar
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(identity.title)
                            .font(.title2.bold())
                            .foregroundStyle(Color.primary)
                            .lineLimit(2)
                        RoleBadge(role: identity.role)
                    }
                    subtitle
                    details
                }
                Spacer(minLength: 0)
            }
        } else {
            VStack(spacing: 8) {
                avatar
                Text(identity.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                subtitle
                RoleBadge(role: identity.role)
                details
            }
        }
    }

    private var avatar: some View {
        AvatarView(url: identity.avatarURL, name: identity.avatarName, size: avatarSize)
    }

    @ViewBuilder
    private var subtitle: some View {
        if let subtitle = identity.subtitle {
            Text(verbatim: subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
        }
    }
}

extension UserIdentityView where Details == EmptyView {
    init(_ identity: UserIdentity, avatarSize: CGFloat, axis: Axis = .horizontal) {
        self.init(identity, avatarSize: avatarSize, axis: axis) { EmptyView() }
    }
}
