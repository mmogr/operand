import ExpressionCore
import TestSupport
import Testing

@testable import Keypad

/// Everything the expression tree holds that is meant to be typed has a key.
/// The switches have no `default`, so a new kind of atom or template is
/// named here before this compiles, and fails until a key types it.
struct KeyCompletenessTests {
    enum AtomKind: CaseIterable {
        case digit, decimalPoint, name, constant, plus, minus, times, divide, equals, defines, comparison, factorial
        case degree, comma

        // The lint counts each case as a branch.
        // swiftlint:disable:next cyclomatic_complexity
        init(_ atom: Atom) {
            self =
                switch atom {
                case .digit: .digit
                case .decimalPoint: .decimalPoint
                case .name: .name
                case .constant: .constant
                case .plus: .plus
                case .minus: .minus
                case .times: .times
                case .divide: .divide
                case .equals: .equals
                case .defines: .defines
                case .comparison: .comparison
                case .factorial: .factorial
                case .degree: .degree
                case .comma: .comma
                }
        }
    }

    enum TemplateKind: CaseIterable {
        case fraction, power, squareRoot, root, function, absoluteValue, brackets, integral, definiteIntegral, sum
        case product, limit, derivative, matrix

        // swiftlint:disable:next cyclomatic_complexity
        init(_ template: Template) {
            self =
                switch template {
                case .fraction: .fraction
                case .power: .power
                case .squareRoot: .squareRoot
                case .root: .root
                case .function: .function
                case .absoluteValue: .absoluteValue
                case .brackets: .brackets
                case .integral: .integral
                case .definiteIntegral: .definiteIntegral
                case .sum: .sum
                case .product: .product
                case .limit: .limit
                case .derivative: .derivative
                case .matrix: .matrix
                }
        }
    }

    /// The atoms and the templates the keys type.
    static let atoms = KeyTable.keys.compactMap { if case .edit(.insert(let atom)) = $0.action { atom } else { nil } }
    static let templates = KeyTable.keys.compactMap { key -> Template? in
        switch key.action {
        case .edit(.insertTemplate(let template)), .edit(.insertTemplateOverOperand(let template)): template
        default: nil
        }
    }

    @Test func everyAtomHasAKey() {
        #expect(Set(Self.atoms.map(AtomKind.init)) == Set(AtomKind.allCases))
        let digits = (0...9).compactMap { Digit($0) }
        #expect(digits.allSatisfy { Self.atoms.contains(.digit($0)) })
        #expect(Comparison.allCases.allSatisfy { Self.atoms.contains(.comparison($0)) })
    }

    @Test func everyTemplateHasAKey() {
        #expect(Set(Self.templates.map(TemplateKind.init)) == Set(TemplateKind.allCases))
    }

    /// Every constant but a family's whole number, which only the engine
    /// gives.
    @Test func everyConstantTheEngineTakesHasAKey() {
        let typed = Self.atoms.compactMap { if case .constant(let constant) = $0 { constant } else { nil } }
        #expect(Set(typed) == Set(Constant.allCases).subtracting([.wholeNumber]))
    }

    /// Every Latin letter, and of the Greek ones a name may hold theta alone.
    /// No key types a name of more than one letter.
    @Test func everyLatinLetterHasAKeyAndOfTheGreekOnlyTheta() {
        let typed = Self.atoms.compactMap { if case .name(let name) = $0 { name.text } else { nil } }
        let latin = (UInt8(ascii: "a")...UInt8(ascii: "z")).flatMap { value in
            [value, value - 32].map { String(UnicodeScalar($0)) }
        }
        #expect(latin.count == 52 && Set(typed) == Set(latin + ["θ", "Θ"]))
    }

    /// The functions with a key are those `FUNCTIONS` names in the engine's
    /// bridge, no more and no fewer but exp, which the key for a power of e types.
    @Test func everyFunctionTheEngineTakesHasAKey() throws {
        let source = String(bytes: try CommittedFile.bytes("bridge/build.py"), encoding: .utf8)
        let table = try #require(
            try source?.firstMatch(of: Regex(#"\nFUNCTIONS = \{([^}]*)\}"#, as: (Substring, Substring).self))
        ).1
        let taken = table.matches(of: /"([a-z]+)":/).map { String($0.1) }
        let typed = Self.templates.compactMap { if case .function(let name) = $0 { name.text } else { nil } }
        #expect(taken.count == 22 && typed.count == 21 && Set(typed) == Set(taken).subtracting(["exp"]))
    }
}
