import SwiftUI

struct FieldDiff {
    enum Change {
        case edit(from: String?, to: String?)
        case proposal(String)
    }

    let label: String
    let change: Change

    init(label: String, from: String?, to: String?) {
        self.label = label
        change = .edit(from: from, to: to)
    }

    init(label: String, proposal: String) {
        self.label = label
        change = .proposal(proposal)
    }
}

struct FieldDiffView: View {
    let diff: FieldDiff

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(diff.label)
                .font(.footnote)
                .foregroundStyle(.secondary)
            values
                .font(.subheadline)
                .monospacedDigit()
        }
    }

    private var values: Text {
        switch diff.change {
        case let .proposal(value):
            return Text(value).fontWeight(.medium).foregroundStyle(Color.primary)
        case let .edit(from, to):
            let old = from.map { Text($0).strikethrough().foregroundStyle(Color.red) }
            let new = to.map { Text($0).fontWeight(.medium).foregroundStyle(Color.green) }
            let arrow = Text(Image(systemName: "arrow.right")).font(.caption).foregroundStyle(Color.secondary)
            switch (old, new) {
            case let (old?, new?): return Text("\(old)  \(arrow)  \(new)")
            case let (old?, nil): return old
            case let (nil, new?): return new
            case (nil, nil): return Text(verbatim: "")
            }
        }
    }
}
