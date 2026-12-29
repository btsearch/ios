import SwiftUI

@main
struct TowerbirdApp: App {
    @State private var app = AppModel()
    @State private var settings = AppSettings()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        EditFormStore.sweep()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // A server switch rebuilds the tree, so no screen keeps the old state
                .id(ObjectIdentifier(app))
                .environment(app)
                .environment(app.catalog)
                .environment(settings)
                .environment(\.coordinateFormat, settings.coordinateFormat)
                .environment(\.unitSystem, settings.units)
                .environment(\.directionsApp, settings.directionsApp)
                .environment(\.imagePipeline, app.images)
                .environment(\.switchServer, SwitchServerAction { switchServer(to: $0) })
                .preferredColorScheme(settings.appearance.colorScheme)
                .task(id: ObjectIdentifier(app)) { await app.start() }
                .onChange(of: scenePhase) { _, phase in app.scenePhaseChanged(to: phase) }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { KeyboardWarmup.start() }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                    app.trimMemory()
                }
        }
    }

    private func switchServer(to server: Server) {
        let wasLocating = app.location.isActive
        app.tearDown()
        Server.saveActive(server)
        let next = AppModel(server: server)
        next.openServerSettings()
        if wasLocating { next.location.start() }
        app = next
    }
}

// A struct, because a bare closure in the environment redraws every view that reads it
struct SwitchServerAction {
    let perform: @MainActor (Server) -> Void

    @MainActor
    func callAsFunction(_ server: Server) {
        perform(server)
    }
}

extension EnvironmentValues {
    @Entry var switchServer = SwitchServerAction { _ in }
}
