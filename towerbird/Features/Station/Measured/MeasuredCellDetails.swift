import SwiftUI

struct MeasuredCellDetails<Lead: View>: View {
    private struct Account: Hashable {
        let isSignedIn: Bool
        let id: String?
    }

    let subject: MeasuredCellSubject
    let metric: CoverageMetric
    let isDark: Bool
    var spacing: CGFloat = 14
    var pickMetric: ((CoverageMetric) -> Void)?
    var didFind: (MeasuredCell) -> Void = { _ in }
    @ViewBuilder let lead: (MeasuredCell?) -> Lead

    @Environment(AppModel.self) private var app
    @State private var measured = LoadState<[MeasuredCell]>.loading

    var body: some View {
        let found = subject.measured(in: shown.value)
        VStack(spacing: 0) {
            switch shown {
            case .failed where found == nil:
                SheetRetryRow(title: "Couldn't load the measurements") { Task { await load() } }
                    .padding(.horizontal, 20)
            case .loaded where found == nil:
                Text("There are no measurements of this cell to show.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20)
            case .loading, .failed, .loaded:
                VStack(spacing: spacing) {
                    lead(found)
                    if let found {
                        MeasuredCellContents(
                            cell: found,
                            owner: subject.owner(measured: shown.value ?? []),
                            azimuth: subject.azimuth,
                            databaseCell: subject.databaseCell,
                            station: subject.coordinate,
                            metric: metric,
                            isDark: isDark,
                            pickMetric: pickMetric,
                            showsPhysicalID: subject.databaseCell != nil
                        )
                    } else {
                        MeasuredCellPlaceholder()
                    }
                }
                .animation(.easeOut(duration: 0.2), value: found == nil)
            }
        }
        .task(id: Account(isSignedIn: app.auth.isSignedIn, id: app.auth.me?.id)) { await load() }
        .task(id: app.records.accountRevision) { _ = try? await app.records.carrierSets.value(for: subject.query) }
        .onChange(of: found?.id, initial: true) { if let found { didFind(found) } }
    }

    private var shown: LoadState<[MeasuredCell]> {
        measured.showingCached(app.records.measuredCells.cachedValue(for: subject.query))
    }

    private func load() async {
        measured = .loading
        guard let result = await LoadState<[MeasuredCell]>.result(of: { try await app.records.measuredCells.value(for: subject.query) }) else { return }
        measured = measured.settled(by: result)
    }
}
