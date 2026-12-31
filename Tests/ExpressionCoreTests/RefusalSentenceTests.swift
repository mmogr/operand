import TestSupport
import Testing

@testable import ExpressionCore

/// Every refusal the reading gives has a sentence of its own, which says which
/// sign, name or number is wrong, and `(×)² − 1` is refused at its `×`.
struct RefusalSentenceTests {
    private static let names: [Name: NameMeaning] = [
        Name("f")!: .function(parameters: 1), Name("g")!: .function(parameters: 2), Name("a")!: .value,
    ]

    /// A line as it is typed, why it does not read, and what it says.
    private struct Case {
        let line: String
        let reason: ReadingRefusal.Reason
        let sentence: String

        init(_ line: String, _ reason: ReadingRefusal.Reason, _ sentence: String) {
            (self.line, self.reason, self.sentence) = (line, reason, sentence)
        }
    }

    private static let lines: [Case] = [
        Case("", .emptyRow, "This line is empty."),
        Case("@frac(1;)", .emptySlot, "This box is empty."),
        Case("2..3", .malformedNumber, "This number has more than one decimal point."),
        Case("..", .malformedNumber, "This number has more than one decimal point."),
        Case("1+.", .malformedNumber, "This decimal point has no digit beside it."),
        Case("--x", .signAfterSign, "This is one sign too many. Use brackets for two, as −(−2)."),
        Case("x25", .numberAfterFactor, "Put × before 25, or make it a power."),
        Case("x1.5", .numberAfterFactor, "Put × before 1.5, or make it a power."),
        Case("x123456789", .numberAfterFactor, "Put × before this number, or make it a power."),
        Case("h@br(3)", .nameBeforeBrackets, "Put × after h, or define h as a function on a line above."),
        Case("2+f", .functionWithoutArguments, "f is a function, so brackets go after it."),
        Case(
            "f@pow(@br(2)!;2)", .powerInsideACall,
            "It is not clear what this is a power of. Put brackets around all of it."
        ),
        Case(
            "@sum(f;1;3;f@br(2))", .variableSpeltAsAFunction,
            "f is a variable here and a function above. Put × after it, or use another name."
        ),
        Case("f@br(1,2)", .wrongArgumentCount, "f takes one value in its brackets."),
        Case("g@br(1)", .wrongArgumentCount, "g takes 2 values in its brackets."),
        Case("@g(1)", .wrongArgumentCount, "g takes 2 values in its brackets."),
        Case("a@br(1,2)", .valueBeforeArguments, "a is a value here and not a function, so it takes no list."),
        Case("h@br(x,x):=x", .repeatedParameter, "x is in these brackets twice. Each needs a name of its own."),
        Case(
            "1/2x", .impliedProductAfterDivide,
            "A product after ÷ can be read in two ways. Use a fraction, or brackets."
        ),
        Case("!", .factorialWithoutOperand, "Something is missing before !."),
        Case("x°", .degreeNotOnANumber, "° goes only straight after a number."),
        Case("30°!", .factorialOfAnAngle, "An angle has no factorial."),
        Case("3!!", .doubleFactorial, "Two ! in a row can be read in two ways. Put brackets around the first."),
        Case(
            "@abs(@mat1x2(1;2))", .barsAroundAMatrix,
            "Bars around a matrix can mean its determinant. Use Determinant for that."
        ),
        Case("007", .leadingZero, "This number starts with a 0 too many."),
        Case("2@pow(3;2)", .powerAfterOperand, "Put × before this power. Without it, this can be read in two ways."),
        Case("2@frac(1;2)", .mixedNumber, "Put + or × before this fraction, as it can mean either."),
        Case("@sqrt(x≥2)", .relationInsideASlot, "≥ goes only between the two sides of a line."),
        Case("f@br(x=2)", .relationInsideASlot, "= goes only between the two sides of a line."),
        Case(
            "x=y=3", .moreThanOneRelation,
            "This is one sign too many. Only two that point the same way go on a line, as 1 < x < 3."
        ),
        Case("@sys(x;y=1)", .rowWithoutARelation, "Each row beside a brace needs a sign such as = or <."),
        Case(
            "@sys(x:=1;y=1)", .definitionInARow,
            "Nothing is defined beside a brace. Put the definition on a line above."
        ),
        Case("1+@sys(x=1;y=1)", .systemNotWhole, "A brace goes on a line by itself."),
        Case("2:=3", .definitionLeftSide, "Only a name, as a, or a name and its brackets, as f(x), can be defined."),
        Case("1,2", .commaOutsideAnArgumentList, "A comma goes only between the values in brackets."),
        Case("@diff(2;x)", .variableNotAName, "Only a name goes here, as x."),
        Case("@add(2)", .functionNameIsAHead, "add cannot be the name of a function. Use another."),
        Case("1+", .missingOperand, "Something is missing after +."),
    ]

    @Test func everyRefusalSaysWhatIsWrongAndWhere() throws {
        for typed in Self.lines {
            let refusal = try #require(Self.refusal(of: typed.line), "\(typed.line)")
            #expect(refusal.reason == typed.reason && refusal.sentence == typed.sentence, "\(typed.line): \(refusal)")
        }
        #expect(
            SmallStack.run {
                Self.refusalOfTooDeepALine()?.sentence == "Too much is nested in this line to work it out."
            })
        #expect(Set(Self.lines.map(\.reason) + [.tooDeep]) == Set(ReadingRefusal.Reason.allCases))
    }

    /// The side is the one with nothing on it, whatever holds the sign.
    @Test func aSignWithNothingBesideItSaysWhichSide() throws {
        for (line, sentence) in [
            ("2x-", "after −"), ("-", "after −"), ("*3", "before ×"), ("*", "on each side of ×"),
            ("+3", "before +"), ("2*+3", "before +"), ("2+*3", "before ×"), ("2/", "after ÷"), ("2*=3", "after ×"),
            ("x=", "after ="), ("=3", "before ="), ("=", "on each side of ="), ("=-3", "before ="),
            ("x=*3", "before ×"),
            ("x<", "after <"), ("1<≤3", "after <"), ("a:=", "after :="), (":=3", "before :="),
            ("h@br(x):=", "after ="), ("@br(1,)", "after the comma"), ("@br(,1)", "before the comma"),
            ("@br(1,,2)", "before the comma"), ("@br(x=,2)", "after ="), ("@sqrt(x+)", "after +"),
            ("@frac(1;2)*", "after ×"), ("@sys(x=;y=1)", "after ="), ("5!*", "after ×"),
        ] {
            let refusal = try #require(Self.refusal(of: line), "\(line)")
            #expect(refusal.sentence == "Something is missing \(sentence).", "\(line)")
        }
    }

    @Test func aTimesInBracketsSquaredLessOneIsRefusedAtTheTimes() throws {
        let tree = try TreeNotation.tree("@pow(@br(*);2)-1")
        do {
            _ = try tree.read()
            Issue.record("it read")
        } catch {
            #expect(error.reason == .missingOperand)
            #expect(TreeNotation.text(tree, selection: error.place) == "@pow(@br({*});2)-1")
        }
    }

    private static func refusal(of line: String) -> ReadingRefusal? {
        guard let tree = try? TreeNotation.tree(line) else { return nil }
        return refusal(of: tree)
    }

    private static func refusal(of tree: ExpressionTree) -> ReadingRefusal? {
        do throws(ReadingRefusal) {
            _ = try tree.read(with: names)
            return nil
        } catch {
            return error
        }
    }

    /// x ÷ 2 ÷ 2 …, one level deeper than a structure is.
    private static func refusalOfTooDeepALine() -> ReadingRefusal? {
        var nodes = [Node(id: NodeID(1), kind: .name(Name("x")!))]
        for index in 0..<Structure.maximumDepth {
            nodes += [
                Node(id: NodeID(2 * index + 2), kind: .divide),
                Node(id: NodeID(2 * index + 3), kind: .digit(Digit(2)!)),
            ]
        }
        return (try? ExpressionTree(root: Slot(nodes))).flatMap(refusal(of:))
    }
}
