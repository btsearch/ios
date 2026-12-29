import SwiftUI

extension EditStationView {
    var azimuthImport: AzimuthImport {
        AzimuthImport(draft: draft, catalog: app.catalog)
    }

    var azimuthsSection: some View {
        let directions = draft.sectors.compactMap(\.direction).map { AzimuthCompass.Direction(azimuth: $0) }
        return Section {
            if !directions.isEmpty {
                AzimuthCompass(directions: directions, color: brand.color, size: 168)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            ForEach(Array(draft.sectors.enumerated()), id: \.element.id) { index, sector in
                sectorRow(sector, name: Sector.name(at: index))
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { draft.removeSector(sector) }
                    }
            }
            Button("Add Azimuth", systemImage: "plus") { withAnimation { draft.addSector() } }
                .disabled(draft.sectors.count >= StationDraft.maxSectors)
            fetchAzimuthsControl(azimuthImport.sources)
        } header: {
            HStack {
                Text("Azimuths")
                Spacer(minLength: 8)
                Text(verbatim: "\(draft.sectors.count)/\(StationDraft.maxSectors)")
                    .monospacedDigit()
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Degrees from north, \(String(Sector.omnidirectional)) = omnidirectional.")
                footerMessages(outcome: azimuthOutcome, validation: draft.sectorMessage)
            }
        }
    }

    private static let azimuthPlaceholder = "\(Azimuth.validDegrees.lowerBound)–\(Sector.omnidirectional)"

    func sectorRow(_ sector: SectorDraft, name: String) -> some View {
        let cellCount = draft.cellCount(of: sector.ref)
        return HStack(spacing: 12) {
            Text(verbatim: name)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 28, alignment: .leading)
            HStack(spacing: 2) {
                TextField(Self.azimuthPlaceholder, text: Binding(
                    get: { draft.sectors.first { $0.id == sector.id }?.azimuth ?? "" },
                    set: { draft.setAzimuth($0, forSectorID: sector.id) }
                ))
                .keyboardType(.numberPad)
                .monospacedDigit()
                .frame(width: 56)
                Text(verbatim: "°")
                    .foregroundStyle(.secondary)
            }
            if sector.degrees == Sector.omnidirectional {
                Text("Omni")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if cellCount > 0 {
                Label {
                    Text(verbatim: String(cellCount))
                } icon: {
                    Image(systemName: "cellularbars")
                }
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(cellCount) cells"))
            }
            Button("Remove Azimuth \(name)", systemImage: "xmark.circle.fill") {
                withAnimation { draft.removeSector(sector) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .foregroundStyle(Color(uiColor: .tertiaryLabel))
        }
    }

    @ViewBuilder
    func fetchAzimuthsControl(_ sources: [AzimuthSource]) -> some View {
        if sources.count == 1, let source = sources.first {
            Button {
                Task { await fetchAzimuths(from: source) }
            } label: {
                fetchLabel(Text(source.fetchTitle), fetch: .azimuths, icon: sourceIcon(source))
            }
            .disabled(runningFetch != nil)
        } else if !sources.isEmpty {
            Menu {
                ForEach(Array(sources.enumerated()), id: \.offset) { _, source in
                    Button {
                        Task { await fetchAzimuths(from: source) }
                    } label: {
                        Text(verbatim: source.title)
                        Text(source.hint)
                    }
                }
            } label: {
                fetchLabel(Text("Fetch Azimuths"), fetch: .azimuths, icon: Image(systemName: "square.and.arrow.down"))
            }
            .disabled(runningFetch != nil)
        }
    }

    @ViewBuilder
    func sourceIcon(_ source: AzimuthSource) -> some View {
        switch source {
        case .emf: Image(systemName: "doc.text")
        case .register: Image(systemName: "building.columns")
        case let .partner(partner): OperatorBadge(brand: app.catalog.brand(forOperatorID: partner.id), size: 22)
        }
    }

    func fetchAzimuths(from source: AzimuthSource) async {
        runningFetch = .azimuths
        defer { runningFetch = nil }
        var outcome: FetchOutcome?
        do {
            if let fetched = try await azimuthImport.fetch(from: source, service: app.service, sibling: partnerSibling), !fetched.degrees.isEmpty {
                if editingCell == nil {
                    presentAzimuthPreview(for: fetched)
                } else {
                    pendingAzimuths = fetched
                }
            } else {
                outcome = .azimuthsNotFound(source)
            }
        } catch {
            outcome = .azimuthsFailed(source)
        }
        withAnimation { azimuthOutcome = outcome }
    }

    func presentPendingAzimuthPreview() {
        guard let pendingAzimuths else { return }
        self.pendingAzimuths = nil
        presentAzimuthPreview(for: pendingAzimuths)
    }

    func presentAzimuthPreview(for fetched: FetchedAzimuths) {
        azimuthPreview = AzimuthPreview(title: fetched.title, subtitle: fetched.subtitle, lines: draft.azimuthPreviewLines(for: fetched.degrees))
    }
}
