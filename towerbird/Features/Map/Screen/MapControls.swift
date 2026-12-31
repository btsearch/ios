import SwiftUI

struct MapControls: View {
    let isRow: Bool

    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        let store = app.mapStore
        let hasLayers = !store.visibleLayers.isEmpty

        GlassGroup {
            stack {
                MapFiltersMenu(context: { store.filterContext }, open: { store.panel = .filters }) { count in
                    Image(systemName: "line.3.horizontal.decrease")
                        .foregroundStyle(count > 0 ? Color.accentColor : Color.primary)
                        .frame(width: 44, height: 44)
                        .overlay(alignment: .topTrailing) {
                            if count > 0 {
                                Text(count.formatted())
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .background(Color.accentColor, in: .capsule)
                                    .offset(x: -3, y: 4)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .contentShape(.rect)
                        .animation(.snappy, value: count)
                }

                divider

                Button {
                    store.panel = .layers
                } label: {
                    Image(systemName: hasLayers ? "square.2.layers.3d.top.filled" : "square.2.layers.3d")
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel("Map style and layers")

                divider

                locationButton

                divider

                tiltButton
            }
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .glassBackground(in: .card, interactive: true)
        }
        .buttonStyle(.plain)
    }

    private var stack: AnyLayout {
        isRow ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
    }

    private var divider: some View {
        Divider().frame(width: isRow ? nil : 28, height: isRow ? 28 : nil)
    }

    private var tiltButton: some View {
        let store = app.mapStore
        let isTilted = store.controller.isTilted
        return Button {
            store.toggleTilt()
        } label: {
            Image(systemName: isTilted ? "view.2d" : "view.3d")
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityLabel("Perspective")
        .accessibilityValue(isTilted ? "3D" : "2D")
    }

    private var locationButton: some View {
        let isDenied = app.location.isDenied
        let isFollowing = app.mapStore.isFollowingUser
        let symbol: String
        let title: LocalizedStringKey
        if isDenied {
            symbol = "location.slash"
            title = "Location access off"
        } else if isFollowing {
            symbol = "location.fill"
            title = "Following your location"
        } else {
            symbol = "location"
            title = "Show my location"
        }
        return Button {
            if isDenied {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } else {
                app.location.start()
                app.mapStore.followUser()
            }
        } label: {
            Image(systemName: symbol)
                .foregroundStyle(isFollowing ? Color.accentColor : Color.primary)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityLabel(title)
        .accessibilityHint(isDenied ? Text("Opens towerbird in the Settings app.") : Text(""))
        .accessibilityAddTraits(isFollowing ? .isSelected : [])
    }
}
