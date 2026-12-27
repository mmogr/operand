import ExpressionCore

extension EngineResult {
    /// What is said beside a result: a set of kinds, each from a fixed table as
    /// a `Sentence` is, and none for a result that needs no word. An engine
    /// names the kinds by their raw values and supplies no text of its own; the
    /// sentences are made here, from the set. `SentenceTests` holds them to a
    /// sentence's shape.
    ///
    /// A kind is added in this file alone: a case of `Kind`, at its place in
    /// the order they are said in, with its `part`. `bridge/remarks.py` holds
    /// the same kinds in the same order, and `fixtures/expressions.json`, which
    /// `make fixtures` writes from these and the bridge's tests read, holds the
    /// two together.
    public struct Remark: Hashable, Sendable, ExpressibleByArrayLiteral {
        public let kinds: Set<Kind>

        /// The remark that says all of `kinds`, or `nil` where they contradict
        /// one another, so that no result is all of them. `everyNumberExcept`
        /// goes with no other: its form lists no solutions, and every other
        /// kind speaks of the solutions listed. A family's whole number is any,
        /// or any but 0.
        public init?(_ kinds: Set<Kind>) {
            guard !kinds.contains(.everyNumberExcept) || kinds.count == 1,
                !kinds.isSuperset(of: [.anyWholeNumber, .anyWholeNumberButZero])
            else { return nil }
            self.kinds = kinds
        }

        /// The remark that says all of `kinds`, which do not contradict one
        /// another; written with none, as `[]`, it says nothing.
        public init(arrayLiteral kinds: Kind...) {
            guard let remark = Remark(Set(kinds)) else { preconditionFailure("\(kinds) contradict one another") }
            self = remark
        }

        /// The remark that says the kinds of these raw values, or `nil` unless
        /// they are the one way `inOrder` writes them.
        public init?(rawValues: [String]) {
            guard let remark = Remark(Set(rawValues.compactMap(Kind.init(rawValue:)))),
                remark.inOrder.map(\.rawValue) == rawValues
            else { return nil }
            self = remark
        }

        /// The kinds in the order they are said in and written in, which is
        /// the order of `Kind`'s cases.
        public var inOrder: [Kind] { Kind.allCases.filter(kinds.contains) }

        /// The kinds as the encoded form of a reply and the saved worksheet
        /// write them: `["any-whole-number","real-solutions-only"]`.
        public var encoded: String {
            "[" + inOrder.map { "\"\($0.rawValue)\"" }.joined(separator: ",") + "]"
        }

        public var isEmpty: Bool { kinds.isEmpty }

        /// Whether the remark comes before the form, as the start of a
        /// sentence the form ends, rather than after it as its own.
        public var leads: Bool { kinds.contains(.everyNumberExcept) }

        /// The remark, as it is shown: a sentence for each kind in turn, and
        /// last one of the values that are not solutions, whichever kinds say
        /// that. `wholeNumber` is the letter the form is shown with for any
        /// whole number, which a remark on a family of solutions names.
        public func text(wholeNumber: Name) -> String {
            var sentences: [String] = []
            var values: [String] = []
            for kind in inOrder {
                switch kind.part(wholeNumber: wholeNumber.text) {
                case .sentence(let sentence): sentences.append(sentence)
                case .value(let value): values.append(value)
                }
            }
            if !values.isEmpty {
                let which = values.joined(separator: ", or ") + (values.count > 1 ? "," : "")
                sentences.append("A value that \(which) is not a solution.")
            }
            return sentences.joined(separator: " ")
        }
    }
}

extension EngineResult.Remark {
    /// One thing said beside a result. The raw value is how the encoded
    /// form writes it, and the cases are in the order they are said in.
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        /// Every number, real or complex, solves the equation but those the
        /// result's form lists, at which the equation as typed has no value:
        /// the form is what is left out, and not the solutions. An engine
        /// says it only of an equation it has shown to be true at the rest.
        case everyNumberExcept = "every-number-except"
        /// The form holds families of solutions, each with the constant for
        /// any whole number in it, as `x = kπ`: every whole number gives a
        /// solution.
        case anyWholeNumber = "any-whole-number"
        /// As `anyWholeNumber`, but that the whole number 0 gives no
        /// solution: the equation as typed has no value there.
        case anyWholeNumberButZero = "any-whole-number-except-zero"
        /// The equation was solved over the real numbers, as over the
        /// complex numbers the engine cannot give every solution, or not
        /// show that there are no others.
        case realSolutionsOnly = "real-solutions-only"
        /// The form holds the first of the n solutions of an nth power equal
        /// to something, and the second for an even n, as the others are too
        /// long to give: `r = ³⁶⁰√(A/P) − 1` of `A = P(1 + r)³⁶⁰`.
        case othersLeftOut = "others-are-not-listed"
        /// At some values of the names in the equation other than the one it
        /// was solved for, a solution in the form makes the equation as typed
        /// divide by 0, and is none: `x = a/3` of `a/x = 3` where a is 0. An
        /// engine says it too where it cannot tell whether there are any.
        case notWhereItDividesByZero = "not-where-it-divides-by-zero"
        /// At some values of those names a square root in the equation would
        /// have to be a number that is no square root, as a negative one is
        /// not, and a solution in the form is none: `x = a²` of `√x = a`
        /// where a is −2. An engine says it too where it cannot tell.
        case notWhereARootIsNegative = "not-where-a-root-is-negative"

        fileprivate func part(wholeNumber: String) -> Part {
            switch self {
            case .everyNumberExcept: .sentence("Every number except")
            case .anyWholeNumber: .sentence("Here \(wholeNumber) is any whole number.")
            case .anyWholeNumberButZero: .sentence("Here \(wholeNumber) is any whole number except 0.")
            case .realSolutionsOnly: .sentence("Only the real solutions are listed. There may be complex ones.")
            case .othersLeftOut: .sentence("There are other solutions, which are not listed.")
            case .notWhereItDividesByZero: .value("makes the equation divide by 0")
            case .notWhereARootIsNegative: .value("needs a square root to be negative")
            }
        }
    }
}

/// What a kind adds to the text: a sentence of its own, or which
/// values are not solutions, for the one sentence that says so of
/// each: "A value that …, or …, is not a solution."
private enum Part {
    case sentence(String)
    case value(String)
}
