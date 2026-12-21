/// A key of the encoded form, spelt as it is in the file. Any spelling reads,
/// so the reader sees every key an object holds and can refuse one it does
/// not know; a key enum would let an unknown key pass unseen.
struct CodingName: CodingKey, ExpressibleByStringLiteral {
    let stringValue: String
    var intValue: Int? { nil }

    init(_ name: String) {
        stringValue = name
    }

    init(stringValue: String) {
        self.init(stringValue)
    }

    init?(intValue _: Int) {
        nil
    }

    init(stringLiteral name: String) {
        self.init(name)
    }
}

extension KeyedDecodingContainer<CodingName> {
    /// Refuses the first key, in alphabetical order, that is not in `known`.
    func refuseKeys(except known: Set<String>, in place: String) throws {
        if let extra = allKeys.map(\.stringValue).sorted().first(where: { !known.contains($0) }) {
            throw TreeDecodingError.unexpectedKey(extra, place: place)
        }
    }
}
