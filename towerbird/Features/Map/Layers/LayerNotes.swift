import SwiftUI

struct LayerNotes: View {
    let notes: [String]
    let offersSignIn: Bool

    var body: some View {
        if !notes.isEmpty || offersSignIn {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(notes, id: \.self) { note in
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if offersSignIn {
                    SignInAgainOffer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension View {
    func announcesNew(_ notes: [String]) -> some View {
        onChange(of: notes) { old, new in
            let added = new.filter { !old.contains($0) }
            guard !added.isEmpty else { return }
            var announcement = AttributedString(added.joined(separator: " "))
            // At normal priority VoiceOver drops it for the button's new value
            announcement.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(announcement).post()
        }
    }
}

extension MapStore {
    func layerNotes(under conditions: LayerConditions) -> [String] {
        [zoomNote(under: conditions), countriesNote(under: conditions)].compactMap { $0 } + measurementNotes
    }

    private func zoomNote(under conditions: LayerConditions) -> String? {
        let titles = MapSheetLayer.allCases.filter(conditions.asksToZoomIn).map(\.title)
        guard !titles.isEmpty else { return nil }
        return String(localized: "Zoom in to see: \(String.commaJoined(titles))", comment: "Under the layer buttons, the names of the layers that need a closer zoom")
    }

    private func countriesNote(under conditions: LayerConditions) -> String? {
        switch (conditions.isAvailable(.microwaveLinks), conditions.isAvailable(.plannedEMF)) {
        case (false, false): return String(localized: "No microwave link or planned EMF data for the countries on the map.")
        case (false, true): return String(localized: "No microwave link data for the countries on the map.")
        case (true, false): return String(localized: "No planned EMF data for the countries on the map.")
        case (true, true): break
        }
        let linksShort = isShowing(.microwaveLinks) && missesCountries(.microwaveLinks)
        let plannedEMFShort = isShowing(.plannedEMF) && missesCountries(.plannedEMF)
        switch (linksShort, plannedEMFShort) {
        case (true, true): return String(localized: "Microwave links and planned EMF don't cover every country on the map.")
        case (true, false): return String(localized: "Microwave links don't cover every country on the map.")
        case (false, true): return String(localized: "Planned EMF doesn't cover every country on the map.")
        case (false, false): return nil
        }
    }

    private var measurementNotes: [String] {
        let layers = observed.layers
        guard layers.observations != .off else { return [String(localized: ObservedLayers.measurementsOffNote)] }
        var notes: [String] = []
        if layers.showsRefusedNote {
            notes.append(String(localized: ObservedLayers.ownDataUnavailableNote))
        }
        switch observed.trails.privateCountries {
        case .all: notes.append(String(localized: ObservedLayers.privateCountriesNote))
        case .some: notes.append(String(localized: "Some countries don't share measurements publicly, so their trails and estimated stations aren't shown."))
        case nil: break
        }
        return notes
    }
}
