import Observation

@MainActor
@Observable
final class ListPage {
    var sort = ListSort.updated
    @ObservationIgnored var hasLoaded = false
}
