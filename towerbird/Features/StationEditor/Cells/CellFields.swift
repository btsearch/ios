import SwiftUI

struct SharedAreaCodeLabel: View {
    let field: CellField
    let rat: Rat

    static func title(field: CellField, rat: Rat) -> String {
        rat == .nr ? "\(field.label) (SA)" : field.label
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: Self.title(field: field, rat: rat))
            Text("All \(rat.name) cells")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct CellNumberField: View {
    let isRequired: Bool
    @Binding var text: String

    var body: some View {
        let placeholder: LocalizedStringKey = isRequired ? "Required" : "Optional"
        TextField(placeholder, text: $text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
    }
}
