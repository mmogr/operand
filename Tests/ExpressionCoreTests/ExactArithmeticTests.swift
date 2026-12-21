import TestSupport
import Testing

@testable import ExpressionCore

/// Rows typed in `TreeNotation`, read to their structure, and worked out by
/// the native arithmetic. Every number in the table agrees with Python's
/// `fractions.Fraction` given the same expression.
struct ExactArithmeticTests {
    /// What `row` works out to, as `FractionTests.text` writes a number, or
    /// the name of the refusal.
    static func outcome(_ row: String) throws -> String {
        do {
            return FractionTests.text(try TreeNotation.tree(row).read().exactValue())
        } catch let refusal as ArithmeticRefusal {
            return "\(refusal)"
        }
    }

    static let cases: [(row: String, outcome: String)] = [
        ("1+2", "3"), ("2-3-4", "-5"), ("-5", "-5"), ("-0", "0"), ("2*-3", "-6"), ("8/2/2", "2"),
        ("@frac(1;3)+@frac(1;6)", "1/2"), ("1/3+1/6", "1/2"), ("@frac(6;4)", "3/2"), ("-@frac(6;4)", "-3/2"),
        ("@frac(-6;4)", "-3/2"), ("@frac(6;-4)", "-3/2"), ("@frac(-6;-4)", "3/2"), ("@frac(0;-4)", "0"),
        ("@frac(@frac(1;2);@frac(3;4))", "2/3"), ("@frac(@frac(1;2);@frac(3;4))/@frac(5;6)", "4/5"),
        ("@frac(1;2)+@frac(1;3)*@frac(3;4)-@frac(5;6)", "-1/12"), ("@frac(1;@frac(1;@frac(1;7)))", "1/7"),
        ("@br(1+2)*@br(3-4)", "-3"), ("2@br(3+4)", "14"), ("-@br(-3)", "3"), ("-@br(1-1)", "0"),
        ("0.1+0.2", "3/10"), ("1.5*2+0.1+0.2", "33/10"), ("1.50-@frac(3;2)", "0"), ("-.5+2", "3/2"),
        ("@frac(1.5;0.25)", "6"), ("@pow(0.5;-3)", "8"),
        ("@pow(2;10)", "1024"), ("@pow(@br(-2);3)", "-8"), ("-@pow(2;2)", "-4"), ("@pow(@frac(2;3);-2)", "9/4"),
        ("@pow(@frac(-7;3);-3)", "-27/343"), ("@pow(2;@frac(4;2))", "4"), ("@pow(5;0)", "1"),
        ("@pow(0;0)", "1"), ("@pow(@pow(10;10);10)", "1" + String(repeating: "0", count: 100)),
        ("99999999999999999999*99999999999999999999", "9999999999999999999800000000000000000001"),
        ("-123456789012345678901234567890+1", "-123456789012345678901234567889"),
        ("1/0", "divisionByZero"), ("@frac(1;0)", "divisionByZero"), ("@frac(1;1-1)", "divisionByZero"),
        ("@frac(0;0)", "divisionByZero"), ("@pow(0;-1)", "divisionByZero"), ("@pow(@frac(0;5);-2)", "divisionByZero"),
        ("@pow(2;@pow(10;9))", "tooLarge"), ("@pow(10;@pow(10;10))", "tooLarge"),
        ("@pow(@frac(1;2);@pow(10;9))", "tooLarge"), ("@pow(2;-@pow(10;9))", "tooLarge"),
        ("@pow(1;@pow(10;@pow(10;10)))", "tooLarge"), ("@pow(-1;@pow(10;9))", "1"), ("@pow(0;@pow(10;9))", "0"),
        ("@frac(1;0)+@pow(2;@frac(1;2))", "divisionByZero"), ("@pow(2;@frac(1;2))+@frac(1;0)", "needsEngine"),
        ("@pow(2;@frac(1;2))", "needsEngine"), ("x+1", "needsEngine"), ("x+@frac(1;0)", "needsEngine"),
        ("5!", "needsEngine"), ("@sqrt(4)", "needsEngine"), ("@root(3;8)", "needsEngine"), ("@abs(-3)", "needsEngine"),
        ("π", "needsEngine"), ("1=1", "needsEngine"), ("@sin(0)", "needsEngine"), ("@br(1,2)", "needsEngine"),
        ("@pow(2;x)", "needsEngine"), ("@sum(k;1;3;k)", "needsEngine"),
    ]

    @Test func eachRowWorksOutAsTheTableSays() throws {
        for (row, expected) in Self.cases {
            #expect(try Self.outcome(row) == expected, "\(row)")
        }
    }

    /// The power tower's inner power is worked out first, and is itself too
    /// large; `1^(10^10^10)` is refused there, before its base is seen to be 1.
    @Test(.timeLimit(.minutes(1)))
    func aPowerTooLargeForMemoryIsRefusedAtOnce() throws {
        for row in ["@pow(2;@pow(10;9))", "@pow(10;@pow(10;@pow(10;10)))", "@pow(@pow(9;9);@pow(9;9))"] {
            #expect(try Self.outcome(row) == "tooLarge", "\(row)")
        }
    }

    @Test func oneHundredFactorialIsWorkedOutByRepeatedMultiplication() throws {
        let row = (1...100).map(String.init).joined(separator: "*")
        let expected =
            "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518"
            + "286253697920827223758251185210916864000000000000000000000000"
        #expect(try Self.outcome(row) == expected)
        #expect(expected.count == 158)
    }

    @Test func aStructureWithAnythingElseNeedsTheEngine() {
        let name = Structure.name(Name("x")!)
        let one = Structure.whole(WholeNumber(digits: "1")!)
        let structures: [Structure] = [
            name, .constant(.pi), .function(Name("f")!, [one]), .matrix([[one]]), .operation(.factorial, [one]),
            .operation(.mul, [one]), .operation(.add, []), .operation(.div, [one, one, one]),
            .operation(.add, [one, .operation(.mul, [one, .operation(.div, [one, name])])]),
        ]
        for structure in structures {
            #expect(throws: ArithmeticRefusal.needsEngine, "\(structure)") { try structure.exactValue() }
        }
    }

    /// Reading builds no structure deeper than `Structure.maximumDepth`, and
    /// one at that depth is worked out on a phone's small secondary stack.
    @Test func aStructureAtTheDepthBoundIsWorkedOutAndOneDeeperIsTooLarge() {
        let two = Structure.whole(WholeNumber(digits: "2")!)
        let deepest = (0..<Structure.maximumDepth).reduce(two) { inner, _ in .operation(.div, [inner, two]) }
        #expect(SmallStack.run { (try? deepest.exactValue())?.denominator.digits.count == 39 })
        #expect(throws: ArithmeticRefusal.tooLarge) { try Structure.operation(.add, [deepest, two]).exactValue() }
    }

    /// An answer written as a tree, as an engine's result is, reads back as
    /// a structure that works out to the same number.
    @Test func aWorkingOutIsStoppedBetweenOneStepAndTheNextWhenItsCallerAsks() throws {
        let sum = Structure.operation(
            .add,
            (2...50).map {
                .operation(.div, [.whole(WholeNumber(digits: "1")!), .whole(WholeNumber(digits: "\($0)")!)])
            })
        var asked = 0
        #expect(throws: ArithmeticRefusal.stopped) {
            try sum.exactValue(stoppingWhen: {
                asked += 1
                return asked > 10
            })
        }
        #expect(asked == 11)
        #expect(try sum.exactValue(stoppingWhen: { false }) == (try sum.exactValue()))
        #expect(throws: ArithmeticRefusal.needsEngine) {
            try Structure.constant(.pi).exactValue(stoppingWhen: { true })
        }
    }

    @Test func anAnswerWrittenAsATreeReadsBackAsTheSameNumber() throws {
        for (row, expected) in Self.cases where !expected.hasPrefix("needs") && !expected.hasPrefix("too") {
            guard expected != "divisionByZero" else { continue }
            let value = try TreeNotation.tree(row).read().exactValue()
            let tree = try ExpressionTree(writing: value.structure, ids: IdentitySource())
            #expect(try tree.read().exactValue() == value, "\(row)")
        }
    }
}
