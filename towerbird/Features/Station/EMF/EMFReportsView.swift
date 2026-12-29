import SwiftUI

struct EMFReportsRoute: Hashable {
    let reports: [EMFReport]
    let subject: StationSubject
}

struct EMFReportsView: View {
    let route: EMFReportsRoute

    @Environment(AppModel.self) private var app

    private var reports: [EMFReport] { route.reports }

    private var years: [(year: Int, reports: [EMFReport])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: reports) { report in report.date.map { calendar.component(.year, from: $0) } ?? 0 }
        return grouped.keys.sorted(by: >).map { year in
            (year, grouped[year, default: []].sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) })
        }
    }

    var body: some View {
        let latestID = reports.latestMeasurement?.id
        List {
            ForEach(years, id: \.year) { group in
                Section(group.year == 0 ? String(localized: "Undated") : String(group.year)) {
                    ForEach(group.reports) { report in
                        if report.opensAntennas {
                            Button {
                                app.push(.emfAntennas(EMFAntennasRoute(subject: route.subject, reports: reports, reportURL: report.url)))
                            } label: {
                                EMFReportLine(report: report, isLatest: report.id == latestID, opensPDF: false)
                                    .foregroundStyle(Color.primary)
                            }
                            .accessibilityHint("Shows the antennas from this report.")
                        } else if let url = app.server.uploadURL(report.url) {
                            // `.primary` in a link is only a shade of its tint
                            Link(destination: url) {
                                EMFReportLine(report: report, isLatest: report.id == latestID, opensPDF: true)
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        if let url = app.server.uploadURL(report.installationDocumentUrl) {
                            Link(destination: url) {
                                ExternalLinkLabel {
                                    Label {
                                        Text("Filing form")
                                    } icon: {
                                        Image(systemName: "doc.text")
                                            .foregroundStyle(Color.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .stationSubpageTitle("EMF Reports", subject: route.subject)
    }
}

private struct EMFReportLine: View {
    let report: EMFReport
    let isLatest: Bool
    let opensPDF: Bool

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(report.date?.formatted(.dateTime.day().month(.wide)) ?? String(localized: "Undated"))
                        .foregroundStyle(.primary)
                    if let kind {
                        Text(kind)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.secondary)
                            .padding(.horizontal, 7)
                            .frame(height: 20)
                            .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
                    }
                    if isLatest {
                        Text("Latest")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }
                if let issuer = report.issuer?.nonBlankValue {
                    Text(issuer)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer()
            Image(systemName: opensPDF ? "arrow.up.right" : "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityLabel(opensPDF ? Text("Opens the PDF.") : Text(verbatim: ""))
                .accessibilityHidden(!opensPDF)
        }
        .padding(.vertical, 2)
    }

    private var kind: LocalizedStringKey? {
        switch report.kind {
        case .measurement?: "emf-kind-generated"
        case .filing?: "emf-kind-search"
        case .other?, nil: nil
        }
    }
}
