import SwiftUI

extension View {
    func opensMeasuredCell<Item: Identifiable>(_ item: Binding<Item?>, subject: @escaping (Item) -> MeasuredCellSubject) -> some View {
        modifier(MeasuredCellOpening(item: item, subject: subject))
    }
}

private struct MeasuredCellOpening<Item: Identifiable>: ViewModifier {
    @Binding var item: Item?
    let subject: (Item) -> MeasuredCellSubject

    @Environment(AppModel.self) private var app
    @Environment(\.isBesideMap) private var isBesideMap

    func body(content: Content) -> some View {
        content
            .onChange(of: isBesideMap ? item?.id : nil, initial: true) {
                guard isBesideMap, let opened = item else { return }
                item = nil
                app.push(.cell(subject(opened)))
            }
            .sheet(item: isBesideMap ? .constant(nil) : $item) { opened in
                let subject = subject(opened)
                MeasuredCellSheet(subject: subject) { measured in
                    item = nil
                    app.showOnMap(subject.coverage(cellID: measured.id))
                } close: {
                    item = nil
                }
            }
    }
}
