import SwiftUI

enum CardSurface {
    case grouped, glass
}

extension EnvironmentValues {
    @Entry var cardSurface: CardSurface = .grouped
    @Entry var cardDividerInset: CGFloat = 16
}

extension Shape where Self == RoundedRectangle {
    static var card: RoundedRectangle { RoundedRectangle(cornerRadius: 22, style: .continuous) }
}

struct CardRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.primary.opacity(configuration.isPressed ? 0.08 : 0))
            .animation(.easeOut(duration: configuration.isPressed ? 0 : 0.25), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == CardRowButtonStyle {
    static var cardRow: CardRowButtonStyle { CardRowButtonStyle() }
}

struct CardSection<Content: View, Accessory: View>: View {
    let title: Text?
    let content: Content
    let accessory: Accessory

    @Environment(\.cardSurface) private var surface
    @Environment(\.cardDividerInset) private var dividerInset

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory) {
        self.init(title: Text(title), content: content, accessory: accessory)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory) {
        self.init(title: Text(title), content: content, accessory: accessory)
    }

    private init(title: Text?, content: () -> Content, accessory: () -> Accessory) {
        self.title = title
        self.content = content()
        self.accessory = accessory()
    }

    private var hasHeader: Bool { title != nil || Accessory.self != EmptyView.self }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if hasHeader, surface == .grouped {
                header
                    .padding(.horizontal, 16)
            }
            VStack(spacing: 0) {
                if hasHeader, surface == .glass {
                    header
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 2)
                }
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                        if row.id != rows.last?.id {
                            Divider().padding(.leading, dividerInset)
                        }
                    }
                }
            }
            .modifier(CardBackground(surface: surface))
        }
        .padding(.horizontal, 16)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            if let title {
                title
                    .font(surface == .glass ? .subheadline.weight(.semibold) : .footnote.weight(.medium))
                    .foregroundStyle(surface == .glass ? .primary : .secondary)
            }
            Spacer(minLength: 8)
            accessory
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct CardBackground: ViewModifier {
    let surface: CardSurface

    @Environment(\.isOnRaisedPage) private var isOnRaisedPage

    @ViewBuilder
    func body(content: Content) -> some View {
        switch surface {
        case .grouped:
            content.background(isOnRaisedPage ? Color.raised(.secondarySystemGroupedBackground) : Color(uiColor: .secondarySystemGroupedBackground), in: .card)
        case .glass:
            content.glassBackground(in: .card)
        }
    }
}

extension CardSection where Accessory == EmptyView {
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), content: content, accessory: { EmptyView() })
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), content: content, accessory: { EmptyView() })
    }

    init(@ViewBuilder content: () -> Content) {
        self.init(title: nil, content: content, accessory: { EmptyView() })
    }
}

struct DetailRow<Value: View>: View {
    let label: Text
    let value: Value

    init(_ label: LocalizedStringKey, @ViewBuilder value: () -> Value) {
        self.label = Text(label)
        self.value = value()
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ label: S, @ViewBuilder value: () -> Value) {
        self.label = Text(label)
        self.value = value()
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                label
                    .foregroundStyle(.primary)
                Spacer(minLength: 12)
                value
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 2) {
                label
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                value
                    .foregroundStyle(.primary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// Shown as is, so pass `String(localized:)` for words
extension DetailRow where Value == Text {
    init(_ label: LocalizedStringKey, value: String, monospaced: Bool = false) {
        self.init(label) {
            Text(value).monospaced(monospaced)
        }
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ label: S, value: String, monospaced: Bool = false) {
        self.init(label) {
            Text(value).monospaced(monospaced)
        }
    }
}
