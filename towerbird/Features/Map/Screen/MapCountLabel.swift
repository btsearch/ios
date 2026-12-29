import SwiftUI

struct MapCountLabel: View {
    let store: MapStore

    var body: some View {
        let summary = store.summary
        if !summary.isEmpty {
            MapCountContent(summary: summary) { store.summaryTapped() }
        }
    }
}

private struct MapCountContent: View {
    let summary: MapSummary
    let action: () -> Void

    private enum Links {
        case full, short, hidden
    }

    var body: some View {
        Button(action: action) {
            headline
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.leading)
                .contentShape(.card)
        }
        .buttonStyle(.plain)
        .glassBackground(in: .card, interactive: true)
        .accessibilityElement(children: .combine)
        .accessibilityHint(summary.hint)
    }

    @ViewBuilder
    private var headline: some View {
        if let error = summary.errorMessage {
            row { Text(error).lineLimit(2) }
        } else if summary.shown == 0, summary.isLoading {
            row {
                ProgressView()
                    .controlSize(.small)
                Text("Loading locations…")
            }
        } else {
            // Around the whole row, because a rounded width inside it picks a shorter text
            ViewThatFits(in: .horizontal) {
                row { GapText(counts(links: .full)).lineLimit(1) }
                row { GapText(counts(links: .short)).lineLimit(1) }
                row { GapText(wrappedCounts).lineLimit(2) }
            }
            .monospacedDigit()
        }
    }

    private func row<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8) {
            if summary.source == .register, summary.errorMessage == nil {
                Text(summary.source.title(registerName: summary.registerName))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.purple)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.purple.opacity(0.15), in: .capsule)
                    .accessibilityLabel("Permit register")
            }
            content()
            if summary.showsSpinner {
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: 12)
            } else {
                Image(systemName: summary.offersRetry ? "arrow.clockwise" : "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary.opacity(0.7))
                    .frame(width: 12)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .frame(minHeight: 44)
    }

    private var wrappedCounts: AttributedString {
        guard summary.layersFailed else { return counts(links: .short) }
        return summary.plannedEMFFailed && summary.estimatedSitesFailed ? AttributedString(summary.layerFailures) : counts(links: .hidden)
    }

    private func counts(links linksText: Links) -> AttributedString {
        var linkCount = AttributedString()
        if let links = summary.links, links > 0, linksText != .hidden {
            linkCount = AttributedString(linksText == .short ? String(localized: "\(links) links") : String(localized: "\(links) microwave links"))
            emphasize(links, in: &linkCount, isTruncated: summary.linksTruncated)
        }
        return .gapJoined([locationCount, linkCount, AttributedString(summary.layerFailures)])
    }

    private var locationCount: AttributedString {
        guard summary.countsLocations else { return AttributedString() }
        var locations: AttributedString
        if let total = summary.total, summary.isTruncated {
            locations = AttributedString(String(localized: "\(summary.shown) of \(total) locations"))
        } else {
            locations = AttributedString(String(localized: "\(summary.shown) locations"))
        }
        emphasize(summary.shown, in: &locations, isTruncated: summary.isTruncated)
        return locations
    }

    private func emphasize(_ count: Int, in text: inout AttributedString, isTruncated: Bool) {
        guard let range = text.range(of: count.formatted()) ?? text.range(of: String(count)) else { return }
        text[range].font = Font.subheadline.weight(.semibold).monospacedDigit()
        text[range].foregroundColor = isTruncated ? Color.orange : Color.primary
    }
}
