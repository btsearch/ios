import SwiftUI

struct CommitSlider: View {
    let title: Text
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    let resetID: Int

    @State private var draft: Double?
    @State private var isDragging = false

    private static let settleDelay: Duration = .milliseconds(600)

    init(_ title: LocalizedStringKey, value: Binding<Double>, in range: ClosedRange<Double>, step: Double, resetID: Int = 0, format: @escaping (Double) -> String) {
        self.title = Text(title)
        _value = value
        self.range = range
        self.step = step
        self.format = format
        self.resetID = resetID
    }

    var body: some View {
        let shown = draft ?? value
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent {
                Text(format(shown))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: shown))
            } label: {
                title
            }
            Slider(value: Binding(get: { draft ?? value }, set: { draft = $0 }), in: range, step: step, onEditingChanged: { editing in
                isDragging = editing
                if !editing { commit() }
            })
            .accessibilityLabel(title)
            .accessibilityValue(format(shown))
        }
        .padding(.vertical, 2)
        // VoiceOver changes the value without a drag, so it's also committed once it settles
        .task(id: draft) {
            guard draft != nil, !isDragging else { return }
            try? await Task.sleep(for: Self.settleDelay)
            guard !Task.isCancelled else { return }
            commit()
        }
        .onChange(of: value) {
            draft = nil
        }
        .onChange(of: resetID) {
            draft = nil
        }
    }

    private func commit() {
        guard let draft else { return }
        value = draft
        self.draft = nil
    }
}
