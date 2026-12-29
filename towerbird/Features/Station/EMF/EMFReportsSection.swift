import SwiftUI

struct EMFReportsSection: View {
    let reports: EMFReports
    let subject: StationSubject

    @Environment(AppModel.self) private var app

    var body: some View {
        if let state = reports.state {
            CardSection("Reports") {
                switch state {
                case let .loaded(list) where !list.isEmpty:
                    NavigationLink(route: .emfReports(EMFReportsRoute(reports: list, subject: subject))) { label(for: state) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows all EMF reports.")
                case .failed:
                    Button {
                        Task { await reports.load(service: app.service) }
                    } label: {
                        label(for: state)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Tries again.")
                default:
                    label(for: state)
                }
            }
        }
    }

    private func label(for state: LoadState<[EMFReport]>) -> some View {
        HStack(spacing: 8) {
            Text("EMF reports")
                .foregroundStyle(.primary)
            Spacer()
            switch state {
            case .loading:
                Text(verbatim: "0")
                    .redacted(reason: .placeholder)
            case .failed:
                Text(verbatim: .missingValue)
                Image(systemName: "arrow.clockwise")
                    .font(.footnote.weight(.semibold))
            case let .loaded(list):
                Text(list.count.formatted())
                    .monospacedDigit()
                if !list.isEmpty {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .foregroundStyle(.secondary)
        .contentShape(.rect)
    }
}
