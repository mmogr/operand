import ExpressionCore

/// A letter in a system that a line above gives a value, with the number that is, in digits,
/// where it is one short enough to say.
struct ValueAbove: Hashable, Sendable {
    let name: Name
    let number: String?
    /// The most characters of a number that is said.
    private static let longest = 8

    init(_ name: Name, _ value: Structure?) {
        self.name = name
        let text = value.flatMap { try? $0.exactValue() }?.forms.first?.text
        number = text.flatMap { $0.count <= Self.longest ? $0.replacing("-", with: "\u{2212}") : nil }
    }
}

extension Line {
    /// The most letters said with their numbers, which take about a row beside a line.
    private static let mostSaid = 3

    /// "x is 2, from above", for a system, typed or solved, that uses letters a line above
    /// gives values: a letter that is a number is not solved for, and nothing else on the line
    /// says why. Each has its number while they are few and all numbers. It is `nil` for any
    /// other line, and for one that is refused or waits for a value, which says that.
    public var valuesAbove: String? {
        guard !given.isEmpty else { return nil }
        switch state {
        case .empty, .refused, .waitingForInput: return nil
        case .asTyped, .waiting, .answered, .stopped: break
        }
        let numbers = given.compactMap { one in one.number.map { (one.name, $0) } }
        return numbers.count == given.count && given.count <= Self.mostSaid
            ? Said.fromAbove(numbers) : Said.haveValuesAbove(given.map(\.name))
    }
}
