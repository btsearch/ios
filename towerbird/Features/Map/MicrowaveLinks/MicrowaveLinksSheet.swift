import SwiftUI

struct MicrowaveLinksSheet: View {
    let ids: [Int]
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @State private var groups: [MicrowaveLinkGroup] = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if groups.count == 1, let group = groups.first {
                    MicrowaveLinkDetailView(group: group, close: close)
                } else if !groups.isEmpty {
                    list
                } else if let errorMessage {
                    LoadFailureView(title: "Couldn't Load This Microwave Link", systemImage: "antenna.radiowaves.left.and.right.slash", message: errorMessage) { Task { await load() } }
                        .toolbar { closeButton }
                } else {
                    ProgressView()
                }
            }
            .sidePanelPage(isClear: true)
            .navigationDestination(for: Int.self) { id in
                if let group = groups.first(where: { $0.id == id }) {
                    MicrowaveLinkDetailView(group: group, close: close)
                        .sidePanelPage(isClear: true)
                }
            }
        }
        .task { await load() }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(groups) { group in
                    NavigationLink(value: group.id) {
                        HStack(spacing: 8) {
                            MicrowaveLinkRow(group: group)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.cardRow)
                    if group.id != groups.last?.id {
                        Divider().padding(.leading, 60)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 26, style: .continuous))
            .glassBackground(in: .rect(cornerRadius: 26, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .steadyTextColors()
        }
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("\(groups.count) Microwave Links")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { closeButton }
    }

    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Close", systemImage: "xmark", action: close)
        }
    }

    private func load() async {
        guard groups.isEmpty else { return }
        errorMessage = nil
        do {
            let found = try await app.mapStore.microwaveLinks.groups(containing: ids)
            if found.isEmpty { errorMessage = String(localized: "This item no longer exists.") }
            groups = found
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct MicrowaveLinkRow: View {
    let group: MicrowaveLinkGroup

    @Environment(\.unitSystem) private var units

    var body: some View {
        HStack(spacing: 12) {
            MicrowaveLinkMark(group: group, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(group.licenseeName)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    if group.isExpired {
                        Text("Expired")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
                GapText(MicrowaveLinkSummary.line(for: group, units: units))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let number = group.permitNumber {
                    Text(number)
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
