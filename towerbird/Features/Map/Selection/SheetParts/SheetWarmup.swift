import SwiftUI

// The first sheet is slow to build, so one is built while the map is idle
@MainActor
enum SheetWarmup {
    private static let idleDelay: Duration = .seconds(2)
    private static let pause: Duration = .milliseconds(300)
    private static var isDone = false

    static func run(app: AppModel, settings: AppSettings) async {
        guard !isDone else { return }
        try? await Task.sleep(for: idleDelay)
        for focus in [nil, StationFocus(locationID: 0, stationID: 0, origin: .pin)] {
            guard !Task.isCancelled, app.mapStore.selection == nil else { return }
            build(focus: focus, app: app, settings: settings)
            try? await Task.sleep(for: pause)
        }
        isDone = true
    }

    // Outside a window nothing appears, so no data is requested
    private static func build(focus: StationFocus?, app: AppModel, settings: AppSettings) {
        let page = focus.map { StationPage(target: .database($0.stationID)) }
        let sheet = MapSelectionSheet(presented: PresentedSelection(selection: .location(0), focus: focus, page: page))
        let host = UIHostingController(rootView: sheet.environment(app).environment(app.catalog).environment(settings))
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 420)
        host.view.layoutIfNeeded()
    }
}
