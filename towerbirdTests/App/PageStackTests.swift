import Testing
@testable import towerbird

@MainActor
struct PageStackTests {
    private final class Page {}

    private static let station = AppRoute.station(.database(1))
    private static let neighbour = AppRoute.station(.database(2))
    private static let profile = AppRoute.user(username: "anna")
    private static let submissions = AppRoute.you(.submissions)

    @Test func thePickedPageIsApartFromThePagesOverIt() {
        let pages = PageStack()
        pages.path = [Self.station, Self.neighbour, Self.profile]

        #expect(pages.picked == Self.station)
        #expect(pages.pagesOverPicked == [Self.neighbour, Self.profile])

        pages.pagesOverPicked = []
        #expect(pages.path == [Self.station])
    }

    @Test func pickingAnotherPageDropsThePagesOverTheOldOne() {
        let pages = PageStack()
        pages.path = [Self.station, Self.profile]

        pages.picked = Self.neighbour
        #expect(pages.path == [Self.neighbour])

        pages.picked = nil
        #expect(pages.path.isEmpty)
    }

    @Test func aSettingPickedBesideTheListGoesBackToSettingsInANarrowWindow() {
        let pages = PageStack()
        pages.path = [Self.submissions]

        pages.picked = .settings(.server)
        #expect(pages.path == [.settings(.settings), .settings(.server)])
        #expect(pages.picked == .settings(.server))
        #expect(pages.pagesOverPicked.isEmpty)

        pages.picked = Self.submissions
        #expect(pages.path == [Self.submissions])
    }

    @Test func settingsOpenedInANarrowWindowAreNoPageBesideTheList() {
        let pages = PageStack()
        pages.path = [.settings(.settings)]

        #expect(pages.picked == nil)
        pages.pagesOverPicked = [Self.profile]
        #expect(pages.path == [.settings(.settings)])
    }

    @Test func aPageRebuiltInAnotherContainerGetsItsStateBack() {
        let pages = PageStack()
        pages.path = [Self.station]
        let page = pages.states.state(for: Self.station) { Page() }

        pages.path.append(Self.profile)

        #expect(pages.states.state(for: Self.station) { Page() } === page)
    }

    @Test func aPageOpenedAgainStartsFresh() {
        let pages = PageStack()
        pages.path = [Self.station]
        let page = pages.states.state(for: Self.station) { Page() }

        pages.path = []
        #expect(pages.states.state(for: Self.station) { Page() } !== page)
        pages.path = [Self.station]

        #expect(pages.states.state(for: Self.station) { Page() } !== page)
    }

    @Test func theSameStationTwiceInAStackHasTwoStates() {
        let pages = PageStack()
        pages.path = [Self.station, Self.neighbour]
        let first = pages.states.state(for: Self.station) { Page() }

        pages.path.append(Self.station)
        let second = pages.states.state(for: Self.station) { Page() }
        #expect(second !== first)

        pages.path.removeLast()
        #expect(pages.states.state(for: Self.station) { Page() } === first)
    }
}
