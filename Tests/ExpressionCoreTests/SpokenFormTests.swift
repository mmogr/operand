import TestSupport
import Testing

@testable import ExpressionCore

/// What VoiceOver reads: each kind's phrase, grouping said where speech
/// would be ambiguous, numbers, half-typed rows, selections and the cursor.
struct SpokenFormTests {
    /// A row in `TreeNotation` and how it is spoken.
    static let cases: [(String, String)] = [
        // Read rows, spoken as their structure means them.
        ("2@pow(x;2)", "2 x squared"), ("@pow(x;3)", "x cubed"), ("@pow(x;n)", "x to the power n"),
        ("@pow(x;n+1)", "x to the power n plus 1, end power"), ("@pow(x;-1)", "x to the power negative 1"),
        ("@pow(x+1;2)", "open bracket x plus 1 close bracket squared"),
        ("@frac(x;2)", "x over 2"), ("@frac(x+1;2)", "start fraction, x plus 1, over 2, end fraction"),
        ("x+@frac(1;2)", "x plus 1 over 2"), ("@frac(1;2)x", "start fraction, 1, over 2, end fraction x"),
        ("2@frac(x;3)", "2 x over 3"),
        ("@sqrt(x)", "the square root of x"), ("@sqrt(x+1)", "the square root of x plus 1, end root"),
        ("@sqrt(x)y", "the square root of x, end root y"), ("@root(3;x)", "the cube root of x"),
        ("@root(n;x)", "the root with index n of x, end root"),
        ("@abs(x)", "the absolute value of x"), ("@abs(x-1)", "the absolute value of x minus 1, end absolute value"),
        ("5!", "5 factorial"), ("@br(x+1)!", "open bracket x plus 1 close bracket factorial"),
        ("30°", "30 degrees"), ("1°", "1 degree"), ("@sin(30°)", "sine of 30 degrees"),
        ("22.5°", "22 point 5 degrees"), ("-30°", "negative 30 degrees"), ("2*30°", "2 times 30 degrees"),
        ("@pow(30°;2)", "30 degrees squared"), ("x°", "x degrees"), ("30°°", "30 degrees degrees"),
        ("5.°", "5 degrees"), ("@sin(5.°)", "sine of 5 degrees"), ("30°e", "30 degrees times e"),
        ("30°π", "30 degrees times pi"),
        ("@sin(x)", "sine of x"), ("@sin(2x)", "sine of open bracket 2 x close bracket"),
        ("@f(x,y)", "f of open bracket x comma y close bracket"), ("@ln(x)", "natural log of x"),
        ("@int(0;1;@pow(x;2);x)", "the integral from 0 to 1 of x squared, d x"),
        ("@int(@pow(x;2);x)", "the integral of x squared, d x"),
        ("@sum(k;1;n;@pow(k;2))", "the sum from k equals 1 to n of k squared, end sum"),
        ("@prod(k;1;n;k)", "the product from k equals 1 to n of k"),
        (
            "@lim(x;0;@frac(@sin(x);x))",
            "the limit as x approaches 0 of start fraction, sine of x, over x, end fraction, end limit"
        ),
        ("@diff(x;@pow(x;3))", "the derivative with respect to x of x cubed, end derivative"),
        ("y<x+1", "y is less than x plus 1"), ("y>1", "y is greater than 1"),
        ("y≤1", "y is less than or equal to 1"), ("y≥-1", "y is greater than or equal to negative 1"),
        ("1<x≤3", "1 is less than x, which is less than or equal to 3"),
        ("@sys(x=1;)", "System of 2 equations. Row 1 of 2: x equals 1. Row 2 of 2: empty"),
        ("y≤", "y is less than or equal to"), ("@sqrt(x)<", "the square root of x is less than"),
        ("2x+3=7", "2 x plus 3 equals 7"), ("@f(x):=@pow(x;2)", "f of x is defined as x squared"),
        ("@br(1,2)", "open bracket 1 comma 2 close bracket"),
        (
            "@br(2x+3y=8,x-y=-1)",
            "open bracket 2 x plus 3 y equals 8 comma x minus y equals negative 1 close bracket"
        ),
        ("π+ℯ+ⅈ+∞", "pi plus the constant e plus the imaginary unit i plus infinity"), ("e+i", "e plus i"),
        // A signed number as a base or a factorial's operand is grouped.
        ("@pow(@br(-2);2)", "open bracket negative 2 close bracket squared"), ("-@pow(2;2)", "negative 2 squared"),
        ("@br(-3)!", "open bracket negative 3 close bracket factorial"), ("-3!", "negative 3 factorial"),
        ("@pow(@br(-3);n)", "open bracket negative 3 close bracket to the power n"),
        ("-@pow(3;n)", "negative 3 to the power n"),
        ("@pow(@br(-0.5);2)", "open bracket negative 0 point 5 close bracket squared"),
        // "times" wherever the writer puts ×.
        ("2*@pow(3;2)", "2 times 3 squared"), ("3*@pow(2;n)", "3 times 2 to the power n"),
        ("2*@pow(@br(-3);2)", "2 times open bracket negative 3 close bracket squared"),
        ("-2*@pow(3;2)", "negative 2 times 3 squared"),
        ("2*@frac(1;2)", "2 times 1 over 2"), ("x*@br(y+1)", "x times open bracket y plus 1 close bracket"),
        ("-1*3", "negative 1 times 3"), ("x-1*3", "x minus 1 times 3"), ("x-1", "x minus 1"), ("x-y", "x minus y"),
        ("-x", "negative x"), ("2*-3", "2 times negative 3"), ("x--3", "x minus negative 3"),
        ("a@br(b+c)", "a open bracket b plus c close bracket"),
        ("x+@br(y+z)", "x plus open bracket y plus z close bracket"),
        (
            "@mat2x2(1;x;@frac(1;2);-3)",
            "the 2 by 2 matrix, row 1: 1 comma x, row 2: 1 over 2 comma negative 3, end matrix"
        ),
        ("@mat1x1(x)", "the 1 by 1 matrix, row 1: x, end matrix"),
        ("@mat1x2(1;2)", "the 1 by 2 matrix, row 1: 1 comma 2, end matrix"),
        ("@mat2x1(1;2)", "the 2 by 1 matrix, row 1: 1, row 2: 2, end matrix"),
        ("2*@mat1x2(1;2)", "2 times the 1 by 2 matrix, row 1: 1 comma 2, end matrix"),
        ("A*@mat1x1(x)", "A times the 1 by 1 matrix, row 1: x, end matrix"),
        // Numbers: a long whole part grouped, the digits after a point one by one.
        ("1234", "1234"), ("1234567", "1,234,567"), ("3.14159", "3 point 1 4 1 5 9"), ("0.001", "0 point 0 0 1"),
        // Rows that do not read, spoken node by node, "empty" for an empty slot.
        ("@frac(;2)", "empty over 2"), ("2+", "2 plus"),
        ("@frac(2@pow(x;2);)", "start fraction, 2 x squared, over empty, end fraction"),
        ("x2", "x 2"), ("1/2x", "1 divided by 2 x"), ("@int(;x)", "the integral of empty, d x"),
        ("@mat2x2(1;;3;4)", "the 2 by 2 matrix, row 1: 1 comma empty, row 2: 3 comma 4, end matrix"),
        ("@sqrt(x)y+", "the square root of x, end root y plus"), ("", "empty"),
    ]

    @Test func eachRowIsSpokenAsTheTableSays() throws {
        for (row, spoken) in Self.cases {
            #expect(try TreeNotation.tree(row).spokenForm() == spoken, "\(row)")
        }
    }

    /// A row with a sign before a term that `÷` divides, how it is spoken, and
    /// the row that has a fraction there, as an answer has.
    private struct Divided {
        let typed, spoken, fraction: String

        init(_ typed: String, _ spoken: String, _ fraction: String) {
            (self.typed, self.spoken, self.fraction) = (typed, spoken, fraction)
        }
    }

    private static let divided = [
        Divided("x-3x/2", "x minus start fraction, 3 x, over 2, end fraction", "x-@frac(3x;2)"),
        Divided("x+-3x/2", "x minus start fraction, 3 x, over 2, end fraction", "x+-@frac(3x;2)"),
        Divided("x-3/2", "x minus 3 over 2", "x-@frac(3;2)"), Divided("x-a/2", "x minus a over 2", "x-@frac(a;2)"),
        Divided("x-0/2", "x minus 0 over 2", "x-@frac(0;2)"),
        Divided("x-30°/2", "x minus 30 degrees over 2", "x-@frac(30°;2)"),
        Divided("x-3!/2", "x minus start fraction, 3 factorial, over 2, end fraction", "x-@frac(3!;2)"),
        Divided("x-1*3/2", "x minus start fraction, 1 times 3, over 2, end fraction", "x-@frac(1*3;2)"),
        Divided("x-2*-3/2", "x minus start fraction, 2 times negative 3, over 2, end fraction", "x-@frac(2*-3;2)"),
        Divided("x-3x/-2", "x minus start fraction, 3 x, over negative 2, end fraction", "x-@frac(3x;-2)"),
        Divided("x-3x/2*y", "x minus start fraction, 3 x, over 2, end fraction y", "x-@frac(3x;2)y"),
        Divided(
            "x-3x/2/5", "x minus start fraction, start fraction, 3 x, over 2, end fraction, over 5, end fraction",
            "x-@frac(@frac(3x;2);5)"
        ),
        // First in the line, and alone.
        Divided("-3x/2", "negative start fraction, 3 x, over 2, end fraction", "-@frac(3x;2)"),
        Divided("-x/2", "negative x over 2", "-@frac(x;2)"), Divided("-3/2", "negative 3 over 2", "-@frac(3;2)"),
        Divided("-x/2+1", "negative x over 2 plus 1", "-@frac(x;2)+1"),
        Divided("y=-x/2", "y equals negative x over 2", "y=-@frac(x;2)"),
        // In a slot, in brackets and in a matrix's entries.
        Divided(
            "@sqrt(1-3x/2)", "the square root of 1 minus start fraction, 3 x, over 2, end fraction, end root",
            "@sqrt(1-@frac(3x;2))"
        ),
        Divided("@br(1-x/2,3)", "open bracket 1 minus x over 2 comma 3 close bracket", "@br(1-@frac(x;2),3)"),
        Divided(
            "@mat1x2(1-x/2;-x/2)", "the 1 by 2 matrix, row 1: 1 minus x over 2 comma negative x over 2, end matrix",
            "@mat1x2(1-@frac(x;2);-@frac(x;2))"
        ),
        // Of two signs, the first is the term's.
        Divided(
            "x--3x/2", "x minus start fraction, negative 3 x, over 2, end fraction", "x-@frac(-3x;2)"
        ),
        // Terms after one that is divided have signs of their own.
        Divided("-x/2-y", "negative x over 2 minus y", "-@frac(x;2)-y"),
        Divided("-x/2+y/3", "negative x over 2 plus y over 3", "-@frac(x;2)+@frac(y;3)"),
    ]

    @Test func aMinusBeforeADividedTermIsSpokenBeforeTheFraction() throws {
        for row in Self.divided {
            #expect(try TreeNotation.tree(row.typed).spokenForm() == row.spoken, "\(row.typed)")
            #expect(try TreeNotation.tree(row.fraction).spokenForm() == row.spoken, "\(row.fraction)")
        }
    }

    @Test func anAnswerOfTheSameDrawingIsSpokenAsTheTypedLine() throws {
        // After a term, first in the line and alone, from the structure the
        // engine is given and gives.
        for row in ["x-3x/2", "x-3/2", "-3x/2+x", "-3x/2", "-x/2", "-3/2"] {
            let typed = try TreeNotation.tree(row)
            let answer = try ExpressionTree(writing: typed.read(), ids: IdentitySource())
            #expect(answer.spokenForm() == typed.spokenForm(), "\(row)")
        }
    }

    @Test func aSignTypedOnAFractionsTopIsSpokenThere() throws {
        let top = "start fraction, negative 3 x, over 2, end fraction"
        let rows = [
            ("@frac(-3x;2)", top), ("x+@frac(-3x;2)", "x plus \(top)"), ("@br(-3x)/2", top),
            ("x+@br(-3x)/2", "x plus \(top)"), ("2*-3/2", "start fraction, 2 times negative 3, over 2, end fraction"),
            // A row that does not read is spoken as it is typed.
            ("1/2x-3x/2", "1 divided by 2 x minus 3 x divided by 2"),
        ]
        for (row, spoken) in rows { #expect(try TreeNotation.tree(row).spokenForm() == spoken, "\(row)") }
        // The two read to one structure, so only the row says where the sign is.
        #expect(try TreeNotation.tree("x+@frac(-3x;2)").read() == TreeNotation.tree("x-3x/2").read())
    }

    @Test func onlyASignBeforeADivisionIsSpokenOtherwiseThanItReads() throws {
        var others: [String] = []
        for row in try ReadingTests.cases().map(\.row) {
            let tree = try TreeNotation.tree(row)
            if tree.structureToSpeak != (try? tree.read()) { others.append(row) }
        }
        #expect(others == ["-6/2", "-x/2"])
    }

    @Test func aRowTooDeepToReadIsSpokenNodeByNodeWhateverItsSign() throws {
        // With a factor after the last ÷, the −1 joins the product that is
        // there, so the row to speak is a level less than the row as it reads.
        func row(_ divisions: Int) throws -> ExpressionTree {
            try TreeNotation.tree("-x" + String(repeating: "/2", count: divisions) + "*y")
        }
        for divisions in 120...130 {
            let tree = try row(divisions)
            #expect((tree.structureToSpeak == nil) == ((try? tree.read()) == nil), "\(divisions)")
        }
        #expect(try row(125).spokenForm().hasPrefix("negative start fraction, "))
        for divisions in [126, 127] {
            let tree = try row(divisions)
            #expect(throws: ReadingRefusal.self) { try tree.read() }
            #expect(tree.spokenForm().hasPrefix("minus x divided by 2 divided by 2"), "\(divisions)")
        }
    }

    @Test func aSignedChainOfDivisionsAtTheDepthBoundIsSpokenFromItsReading() throws {
        // The longest that reads has no room for a level more, which −3 as −1
        // times 3 would take.
        var (longest, row) = ("", "-3/2")
        while (try? TreeNotation.tree(row).read()) != nil { (longest, row) = (row, row + "/2") }
        let tree = try TreeNotation.tree(longest)
        #expect(tree.structureToSpeak == (try tree.read()))
        #expect(!tree.spokenForm().hasPrefix("negative"))
    }

    @Test func everyKindHasACase() throws {
        var kinds: Set<KindTag> = []
        for (row, _) in Self.cases {
            try TreeNotation.tree(row).root.walk(in: .root) { node, _, _ in kinds.insert(node.kind.parts.tag) }
        }
        #expect(kinds == Set(KindTag.allCases))
    }

    @Test func everyPhraseHasEnglishText() {
        for phrase in Phrase.allCases { #expect(SpokenLanguage.english.phrases[phrase]?.isEmpty == false, "\(phrase)") }
    }

    @Test func aSelectionIsSpokenOnItsOwn() throws {
        let (tree, selection) = try TreeNotation.selection("2x+{@frac(1;2)}")
        #expect(tree.spokenForm(of: selection) == "1 over 2")
        #expect(tree.spokenForm(of: Selection(slot: .root, range: 1..<1)) == "empty")
        #expect(tree.spokenForm(of: Selection(slot: .root, range: 0..<9)).isEmpty)
    }

    @Test func theCursorIsSpokenByItsSlotAndWhatIsBeforeIt() throws {
        let places = [
            ("@frac(x|+1;2)", "in the numerator, after x"), ("@frac(x+1;|)", "in the denominator, empty"),
            ("@frac(x+1;|2)", "in the denominator, at the start"), ("2@pow(x;2)|", "after x squared"),
            ("12|3", "after 12"), ("x+|", "after plus"), ("|x", "at the start"),
            ("@int(0;1|;x;x)", "in the upper limit, after 1"),
            ("@mat2x2(1;2;3|;4)", "in the entry row 2 column 1, after 3"),
            ("@mat1x2(1;@frac(|;2))", "in the numerator of the entry row 1 column 2, empty"),
        ]
        for (text, spoken) in places {
            let (tree, cursor) = try TreeNotation.place(text)
            #expect(tree.spokenPlace(of: cursor) == spoken, "\(text)")
        }
        #expect(try TreeNotation.tree("x").spokenPlace(of: Cursor(slot: .root, offset: 5)).isEmpty)
        let (nested, inner) = try TreeNotation.place("@frac(@frac(|a;b);c)")
        #expect(nested.spokenPlace(of: inner) == "in the numerator of the numerator, at the start")
        let spoken = nested.places.map { nested.spokenPlace(of: $0) }
        #expect(Set(spoken).count == spoken.count, "\(spoken)")
    }

    @Test func everyTreeWithinTheBoundsIsSpokenWithoutTrapping() throws {
        for seed in UInt64(1)...300 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            #expect(!tree.spokenForm().isEmpty, "seed \(seed)")
            for cursor in tree.places.prefix(20) { #expect(!tree.spokenPlace(of: cursor).isEmpty, "seed \(seed)") }
        }
        let bound = ExpressionTree.maximumNodes - 1
        let chain = try ExpressionTree(
            root: Slot((1...bound).map { Node(id: NodeID($0), kind: $0 % 2 == 1 ? .digit(Digit(1)!) : .divide) }))
        let deepest = try TreeBoundsTests.deepest()
        let quotient = try ExpressionTree(
            root: Slot((1...255).map { Node(id: NodeID($0), kind: $0 % 2 == 1 ? .digit(Digit(1)!) : .divide) }))
        #expect((try? quotient.read()) != nil)
        for tree in [chain, deepest, quotient] { #expect(SmallStack.run { !tree.spokenForm().isEmpty }) }
    }

    @Test func noTwoDifferentStructuresSoundTheSame() throws {
        var heard: [String: Structure] = [:]
        var same = 0
        for seed in UInt64(1)...4_000 {
            var generator = StructureGenerator(seed: seed)
            let structure = generator.line()
            guard let tree = try? ExpressionTree(writing: structure, ids: IdentitySource()) else { continue }
            let spoken = tree.spokenForm()
            if let earlier = heard[spoken], earlier != structure {
                same += 1
                Issue.record("\(spoken)")
            }
            heard[spoken] = structure
        }
        let matrices = heard.keys.filter { $0.contains("matrix") }.count
        print(
            "SpokenFormTests: \(heard.count) spoken forms, \(matrices) with a matrix, \(same) shared by two structures")
        #expect(same == 0)
    }
}
