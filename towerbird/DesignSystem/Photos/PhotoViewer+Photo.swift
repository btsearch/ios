import Foundation

extension PhotoViewer.Item {
    init(photo: Photo, context: PhotoViewer.Context?, operatorName: (Int) -> String) {
        let selections = photo.selections ?? []
        let isMain: Bool = switch context {
        case let .station(id): selections.contains { $0.stationId == id && $0.isMain == true }
        case .profile: !selections.isEmpty && selections.allSatisfy { $0.isMain == true }
        case nil: false
        }
        let starsMain = selections.contains { $0.isMain == true } && selections.contains { $0.isMain != true }
        self.init(
            id: photo.id,
            url: photo.displayURL,
            fullURL: photo.fullURL,
            note: photo.note?.nonBlankValue,
            author: photo.author,
            takenAt: photo.takenAt,
            uploadedAt: photo.createdAt,
            isMain: isMain,
            stations: selections.compactMap { selection in
                selection.station.map { station in
                    StationTag(
                        label: [station.operatorId.map(operatorName), station.displayID].compactMap { $0 }.joined(separator: " "),
                        isStarred: starsMain && selection.isMain == true
                    )
                }
            },
            place: photo.location.map(Self.placeLabel),
            width: photo.width,
            height: photo.height,
            report: ReportSubject(target: .photo(photo.id), author: photo.author)
        )
    }

    private static func placeLabel(_ location: Location) -> String {
        String.commaJoined(location.city, location.address).nonBlankValue ?? Location.numberedTitle(location.id)
    }
}
