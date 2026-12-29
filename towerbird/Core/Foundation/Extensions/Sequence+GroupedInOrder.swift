extension Sequence {
    func groupedInOrder<Key: Hashable>(by key: (Element) -> Key) -> [(key: Key, elements: [Element])] {
        var groups: [(key: Key, elements: [Element])] = []
        var positions: [Key: Int] = [:]
        for element in self {
            let elementKey = key(element)
            if let position = positions[elementKey] {
                groups[position].elements.append(element)
            } else {
                positions[elementKey] = groups.count
                groups.append((elementKey, [element]))
            }
        }
        return groups
    }
}
