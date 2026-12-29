import SwiftUI

struct SubmissionChangesSections: View {
    let diff: SubmissionDiff
    let action: Submission.Action
    let openPhotos: ([PhotoViewer.Item], Int) -> Void

    var body: some View {
        if diff.isEmpty, diff.isCompared, action == .update {
            Section {
                Text("This submission doesn't change anything.")
                    .foregroundStyle(.secondary)
            }
        }
        if !diff.station.isEmpty {
            Section("Station") {
                fieldRows(diff.station)
            }
        }
        if !diff.location.isEmpty {
            Section {
                fieldRows(diff.location)
            } header: {
                Text("Location")
            } footer: {
                if let note = diff.moveNote { Text(note) }
            }
        }
        if !diff.sectors.isEmpty {
            Section("Azimuths") {
                ForEach(diff.sectors) { row in
                    sectorRow(row)
                }
            }
        }
        ForEach(diff.cellGroups) { group in
            Section(group.title) {
                ForEach(group.rows) { row in
                    SubmissionCellRow(row: row)
                }
            }
        }
        if !diff.photoLines.isEmpty {
            Section("Photos") {
                ForEach(diff.photoLines) { line in
                    photoRow(line)
                }
            }
        }
    }

    private func photoRow(_ line: SubmissionDiff.PhotoLine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(line.text)
            if let hint = line.hint {
                Text(hint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !line.thumbs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(line.thumbs.enumerated()), id: \.element.id) { index, thumb in
                            Button {
                                openPhotos(line.thumbs.map { PhotoViewer.Item(id: $0.id, url: $0.displayURL, isMain: $0.isMain) }, index)
                            } label: {
                                RemoteImage(url: thumb.thumbURL, pointSize: 64)
                                    .frame(width: 64, height: 64)
                                    .clipShape(.rect(cornerRadius: 10, style: .continuous))
                                    .opacity(line.kind == .removed ? 0.5 : 1)
                                    .overlay(alignment: .topLeading) {
                                        if thumb.isMain {
                                            MainPhotoMark(isMain: true, size: .thumbnail)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Photo \(index + 1)"))
                            .accessibilityValue(thumbValue(thumb, removed: line.kind == .removed))
                        }
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func thumbValue(_ thumb: SubmissionDiff.PhotoThumb, removed: Bool) -> String {
        if removed { return String(localized: "To be removed") }
        return thumb.isMain ? String(localized: "Main photo") : ""
    }

    private func fieldRows(_ fields: [FieldDiff]) -> some View {
        ForEach(Array(fields.enumerated()), id: \.offset) { _, field in
            FieldDiffView(diff: field)
                .accessibilityElement(children: .combine)
        }
    }

    private func sectorRow(_ row: SubmissionDiff.SectorRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldDiffView(diff: row.change)
            if !row.bands.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(row.bands, id: \.self) { band in
                        BandChip(generation: band.generation, label: band.label, code: band.code)
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct SubmissionCellRow: View {
    let row: SubmissionDiff.CellRow

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                GapText(row.title)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .strikethrough(row.kind == .removed)
                    .foregroundStyle(titleColor)
                Spacer(minLength: 8)
                switch row.kind {
                case .added:
                    Text("Added", comment: "Tag on a cell a submission adds")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                case .removed:
                    Text("Removed", comment: "Tag on a cell a submission removes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                case .changed:
                    EmptyView()
                }
            }
            ForEach(Array(row.changedFields.enumerated()), id: \.offset) { _, field in
                FieldDiffView(diff: field)
            }
            if !row.proposedFields.isEmpty {
                FlowLayout(spacing: 12, lineSpacing: 4) {
                    ForEach(row.proposedFields, id: \.self) { field in
                        HStack(spacing: 4) {
                            Text(field.label)
                                .foregroundStyle(.secondary)
                            Text(field.value)
                                .monospacedDigit()
                                .strikethrough(row.kind == .removed)
                        }
                    }
                }
                .font(.subheadline)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var titleColor: Color {
        switch row.kind {
        case .added: .green
        case .removed: .red
        case .changed: .primary
        }
    }
}
