/// One decimal digit, 0 to 9. A number is a run of digit nodes, and decimal
/// points, in a row: each digit is a node of its own.
public struct Digit: Hashable, Sendable {
    public let value: Int

    /// `nil` unless `value` is from 0 to 9.
    public init?(_ value: Int) {
        guard (0...9).contains(value) else { return nil }
        self.value = value
    }
}
