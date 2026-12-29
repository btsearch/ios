import SwiftUI

private struct SearchValueGroup: Identifiable {
    let countryCode: String?
    var options: [SearchValueOption]

    var id: String { countryCode ?? "" }

    var title: Text? {
        countryCode.map { Text(verbatim: Country.flaggedName(for: $0)) }
    }

    static func grouping(_ options: [SearchValueOption]) -> [SearchValueGroup] {
        var groups: [SearchValueGroup] = []
        for option in options {
            if let index = groups.firstIndex(where: { $0.countryCode == option.groupCountryCode }) {
                groups[index].options.append(option)
            } else {
                groups.append(SearchValueGroup(countryCode: option.groupCountryCode, options: [option]))
            }
        }
        return groups
    }
}

struct SearchValuesView: View {
    let model: SearchFieldModel
    let values: SearchValuesAssist

    @Environment(AppModel.self) private var app
    @State private var pickedDate: Date

    init(model: SearchFieldModel, values: SearchValuesAssist) {
        self.model = model
        self.values = values
        _pickedDate = State(initialValue: APIDate.day(values.selected.first) ?? .now)
    }

    private var keyword: SearchKeyword { values.keyword }

    var body: some View {
        let options = SearchValueOptions.filtered(SearchValueOptions.options(for: keyword, catalog: app.catalog), by: values.typed)
        let groups = SearchValueGroup.grouping(options)
        let typed = values.typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let showsInsert = !typed.isEmpty && keyword.acceptsTypedValue

        VStack(alignment: .leading, spacing: 14) {
            header

            if let hint = keyword.hint {
                hintBox(Text(hint))
            }

            if showsInsert {
                insertRow
            }

            ForEach(groups) { group in
                ResultGroup(title: groups.count > 1 ? group.title : nil, dividerInset: 16) {
                    ForEach(group.options) { option in
                        row(for: option)
                    }
                }
            }

            if keyword.kind == .date {
                datePicker
            }

            if values.isEditing {
                removeRow
            }

            if options.isEmpty, !showsInsert, keyword.hint == nil, keyword.kind != .date {
                Group {
                    if keyword.needsCatalog, !app.catalog.isLoaded {
                        ProgressView()
                    } else {
                        Text("Nothing matches “\(typed)”")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
        }
        .buttonStyle(.plain)
    }

    private var header: some View {
        HStack(spacing: 6) {
            SearchBackButton { model.goBack() }
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: keyword.key)
                    .font(.body.weight(.semibold))
                    .monospaced()
                    .foregroundStyle(Color.accentColor)
                Text(keyword.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if keyword.isMultiValue {
                Button("Done") { model.goBack() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.horizontal, 10)
    }

    private func hintBox(_ hint: Text) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            hint
            if let example = keyword.hintExample {
                Text("Example: \(Text(verbatim: "\(keyword.key) \(example)").monospaced())")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
    }

    private var insertRow: some View {
        ResultGroup(dividerInset: 16) {
            Button { model.pick(values.insertValue, adding: true) } label: {
                HStack(spacing: 8) {
                    Text("Insert")
                        .foregroundStyle(.secondary)
                    SearchTokenCapsule(token: SearchToken(key: keyword.name, values: [values.insertValue]))
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
        }
    }

    private var datePicker: some View {
        VStack(spacing: 10) {
            DatePicker("Date", selection: $pickedDate, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            Button { model.pick(APIDate.dayString(pickedDate), adding: true) } label: {
                Text("Apply")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.accentColor)
        }
        .padding(.horizontal, 10)
    }

    private var removeRow: some View {
        ResultGroup(dividerInset: 16) {
            Button(role: .destructive) { model.removeEditedFilter() } label: {
                Label("Remove Filter", systemImage: "trash")
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
        }
    }

    private func row(for option: SearchValueOption) -> some View {
        let isSelected = values.selected.contains { $0.caseInsensitiveCompare(option.value) == .orderedSame }
        return Button { model.pick(option.value) } label: {
            HStack(spacing: 10) {
                if let brand = option.brand {
                    OperatorBadge(brand: brand, size: 24)
                }
                if let countryCode = option.countryCode {
                    Text(verbatim: Country.flag(for: countryCode))
                }
                Text(verbatim: option.label)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                ForEach(option.tags, id: \.self) { tag in
                    TechTag(text: tag)
                }
                Spacer(minLength: 8)
                if let code = option.code {
                    Text(verbatim: code)
                        .font(.footnote)
                        .monospaced()
                        .foregroundStyle(.secondary)
                }
                if keyword.isMultiValue {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .opacity(isSelected ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct TechTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 6, style: .continuous))
    }
}
