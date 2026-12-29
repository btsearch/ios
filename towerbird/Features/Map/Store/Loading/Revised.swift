struct Revised<Value>: Equatable {
    let value: Value
    let revision: Int

    init(_ value: Value, revision: Int) {
        self.value = value
        self.revision = revision
    }

    static func == (lhs: Revised, rhs: Revised) -> Bool {
        lhs.revision == rhs.revision
    }
}
