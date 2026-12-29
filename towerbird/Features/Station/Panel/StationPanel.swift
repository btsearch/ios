import SwiftUI

@MainActor
protocol StationPanelModel: AnyObject, Observable {
    associatedtype Record

    var record: LoadState<Record> { get }
    var actionError: String? { get set }

    func registerName(catalog: Catalog) -> String

    func load(service: TowerbirdService, catalog: Catalog, records: RecordCache) async
    func reload(service: TowerbirdService, catalog: Catalog, records: RecordCache, signedIn: Bool) async
}

extension StationPanelModel {
    func load(using app: AppModel) async {
        await load(service: app.service, catalog: app.catalog, records: app.records)
    }

    func reload(using app: AppModel) async {
        await reload(service: app.service, catalog: app.catalog, records: app.records, signedIn: app.auth.isSignedIn)
    }
}

struct StationPanel<Model: StationPanelModel, Content: View>: View {
    @Bindable var model: Model
    let source: Binding<StationSource>?
    @ViewBuilder let content: (Model.Record) -> Content

    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            switch model.record {
            case let .loaded(record):
                content(record)
            case let .failed(message):
                ContentUnavailableView {
                    Label("Couldn't Load Station", systemImage: "antenna.radiowaves.left.and.right.slash")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") { Task { await model.reload(using: app) } }
                    if let source {
                        StationSourcePicker(selection: source, registerName: model.registerName(catalog: app.catalog))
                    }
                }
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .errorAlert($model.actionError)
        .task { await model.load(using: app) }
    }
}
