import SwiftUI

struct SearchProblemNote: View {
    let problem: SearchProblem
    let fix: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            message
                .font(.subheadline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if canFix {
                Button("Fix", action: fix)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private var canFix: Bool {
        guard case .unknownKeyword = problem else { return false }
        return true
    }

    private var message: Text {
        switch problem {
        case let .unknownKeyword(typed, suggestion):
            return Text("There's no \(Self.code(typed + ":")) filter. Did you mean \(Self.code(suggestion + ":"))?")
        case let .invalidValue(key, value):
            return Text("The \(Self.code(key + ":")) filter doesn't accept “\(value)”.")
        }
    }

    private static func code(_ text: String) -> Text {
        Text(verbatim: text).monospaced()
    }
}
