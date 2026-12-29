import SwiftUI

struct AzimuthPreviewSheet: View {
    let preview: AzimuthPreview
    let onApply: (Set<String>) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var ticked: Set<String>

    init(preview: AzimuthPreview, onApply: @escaping (Set<String>) -> Void) {
        self.preview = preview
        self.onApply = onApply
        _ticked = State(initialValue: Set(preview.lines.filter { $0.kind != .unchanged }.map(\.id)))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(preview.lines) { line in
                        row(line)
                    }
                } header: {
                    if let subtitle = preview.subtitle {
                        Text(subtitle)
                    }
                } footer: {
                    Text("\(ticked.count) changes selected")
                }
            }
            .navigationTitle(preview.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply", systemImage: "checkmark") {
                        onApply(ticked)
                        dismiss()
                    }
                    .disabled(ticked.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ line: AzimuthPreviewLine) -> some View {
        let isTicked = ticked.contains(line.id)
        return Button {
            if isTicked { ticked.remove(line.id) } else { ticked.insert(line.id) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isTicked ? Color.accentColor : Color(uiColor: .tertiaryLabel))
                    .accessibilityHidden(true)
                Text(verbatim: line.current.map { Azimuth($0).shortTitle } ?? .missingValue)
                    .foregroundStyle(Color.secondary)
                Image(systemName: "arrow.right")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
                Text(verbatim: Azimuth(line.next).shortTitle)
                    .fontWeight(.semibold)
                Spacer(minLength: 8)
                note(for: line)
                    .font(.subheadline)
                    .multilineTextAlignment(.trailing)
            }
            .monospacedDigit()
            .foregroundStyle(Color.primary)
            .contentShape(.rect)
        }
        .disabled(line.kind == .unchanged)
        .accessibilityAddTraits(isTicked ? .isSelected : [])
    }

    @ViewBuilder
    private func note(for line: AzimuthPreviewLine) -> some View {
        switch line.kind {
        case .changed:
            Group {
                if line.cellCount > 0 {
                    Text("Change, \(line.cellCount) cells stay assigned")
                } else {
                    Text("Change")
                }
            }
            .foregroundStyle(.orange)
        case .unchanged:
            Text("No changes")
                .foregroundStyle(Color.secondary)
        case .added:
            Text("New azimuth")
                .foregroundStyle(.green)
        }
    }
}
