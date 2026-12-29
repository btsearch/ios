import SwiftUI

extension Binding where Value == Bool {
    init<Wrapped>(isPresent value: Binding<Wrapped?>) {
        self.init(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
