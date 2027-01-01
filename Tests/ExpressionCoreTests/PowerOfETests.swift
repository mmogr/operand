import TestSupport
import Testing

@testable import ExpressionCore

/// What the engine writes as `exp( )` is drawn and read aloud as the power of e that a key
/// types, in each place a structure can hold one, and reads back as it. It is said as a
/// typed one is, with e named as the constant it is.
struct PowerOfETests {
    /// A structure, the row it is written as and what is said of it.
    private struct Case {
        let structure: String
        let row: String
        let spoken: String

        init(_ structure: String, _ row: String, _ spoken: String) {
            (self.structure, self.row, self.spoken) = (structure, row, spoken)
        }
    }

    private static let cases: [Case] = [
        Case(#"["exp",2]"#, "@pow(ℯ;2)", "the constant e squared"),
        Case(#"["exp",["add","x",1]]"#, "@pow(ℯ;x+1)", "the constant e to the power x plus 1, end power"),
        // A term, a factor after a number, after a name and before one, and with a sign.
        Case(#"["add",["ln",2],["exp",2]]"#, "@ln(2)+@pow(ℯ;2)", "natural log of 2 plus the constant e squared"),
        Case(#"["mul",2,["exp","x"]]"#, "2@pow(ℯ;x)", "2 the constant e to the power x"),
        Case(#"["mul","x",["exp","x"]]"#, "x@pow(ℯ;x)", "x the constant e to the power x"),
        Case(
            #"["mul",["exp","x"],["sin","x"]]"#, "@pow(ℯ;x)@sin(x)",
            "the constant e to the power x, end power sine of x"),
        Case(
            #"["mul",-1,["exp",["mul",-1,"x"]]]"#, "-@pow(ℯ;-x)",
            "negative the constant e to the power negative x, end power"),
        // The top and the bottom of a quotient.
        Case(
            #"["div",["exp","x"],["exp",["mul",2,"x"]]]"#, "@frac(@pow(ℯ;x);@pow(ℯ;2x))",
            "start fraction, the constant e to the power x, over the constant e to the power 2 x, "
                + "end power, end fraction"
        ),
        // A power taken of one, which has its brackets, and one in an exponent.
        Case(
            #"["pow",["exp","x"],2]"#, "@pow(@pow(ℯ;x);2)",
            "open bracket the constant e to the power x close bracket squared"
        ),
        Case(
            #"["pow",2,["exp","x"]]"#, "@pow(2;@pow(ℯ;x))", "2 to the power the constant e to the power x, end power"
        ),
        Case(
            #"["exp",["exp","x"]]"#, "@pow(ℯ;@pow(ℯ;x))",
            "the constant e to the power the constant e to the power x, end power"),
        // In a root, a function, bars, before a factorial's mark, in a cell and in an integral.
        Case(
            #"["sqrt",["exp","x"]]"#, "@sqrt(@pow(ℯ;x))", "the square root of the constant e to the power x, end root"),
        Case(
            #"["sin",["exp","x"]]"#, "@sin(@pow(ℯ;x))",
            "sine of open bracket the constant e to the power x close bracket"),
        Case(
            #"["abs",["exp","x"]]"#, "@abs(@pow(ℯ;x))",
            "the absolute value of the constant e to the power x, end absolute value"),
        Case(#"["factorial",["exp",2]]"#, "@pow(ℯ;2)!", "open bracket the constant e squared close bracket factorial"),
        Case(
            #"["matrix",[["exp","x"],1]]"#, "@mat1x2(@pow(ℯ;x);1)",
            "the 1 by 2 matrix, row 1: the constant e to the power x comma 1, end matrix"
        ),
        Case(
            #"["integral",["exp","x"],"x"]"#, "@int(@pow(ℯ;x);x)",
            "the integral of the constant e to the power x, d x"
        ),
        // The sides of an equation, of a chain and a pair.
        Case(#"["eq","x",["exp",3]]"#, "x=@pow(ℯ;3)", "x equals the constant e cubed"),
        Case(
            #"["lt",["le",["exp",-1],"x"],["exp",1]]"#, "@pow(ℯ;-1)≤x<@pow(ℯ;1)",
            "the constant e to the power negative 1 is less than or equal to x, which is less than "
                + "the constant e to the power 1"
        ),
        Case(
            #"["tuple",["exp",2],1]"#, "@br(@pow(ℯ;2),1)", "open bracket the constant e squared comma 1 close bracket"),
        // An argument of a function with two.
        Case(
            #"["f",["exp","x"],1]"#, "@f(@pow(ℯ;x),1)",
            "f of open bracket the constant e to the power x comma 1 close bracket"),
    ]

    private static func structure(_ text: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(text))
    }

    @Test func aPowerOfEIsWrittenAsItsKeyTypesItInEachPlace() throws {
        for example in Self.cases {
            let shown = try Self.structure(example.structure).withPowersOfE
            let tree = try ExpressionTree(writing: shown, ids: IdentitySource())
            #expect(TreeNotation.text(tree) == example.row, "\(example.structure)")
            #expect(tree.spokenForm() == example.spoken, "\(example.structure)")
            #expect(try tree.read() == shown && !shown.names.contains(Self.exponential), "\(example.structure)")
        }
    }

    private static let exponential = Name("exp")!

    /// Any structure, with a power of e wherever a sine was drawn.
    @Test func whatIsDrawnReadsBackAsTheStructureItWasWrittenFrom() throws {
        var (compared, same) = (0, 0)
        for seed in UInt64(1)...12_000 {
            var generator = StructureGenerator(seed: seed)
            let given = generator.line()
            guard Self.withExponentials(given) != given else {
                #expect(given.withPowersOfE == given, "seed \(seed)")
                same += 1
                continue
            }
            let shown = Self.withExponentials(given).withPowersOfE
            #expect(shown.withPowersOfE == shown, "seed \(seed)")
            guard let tree = try? ExpressionTree(writing: shown, ids: IdentitySource()) else {
                #expect((try? ExpressionTree(writing: given, ids: IdentitySource())) == nil, "seed \(seed)")
                continue
            }
            #expect(try tree.read() == shown.withSignsBeforeFractions, "seed \(seed)")
            compared += 1
        }
        print("PowerOfETests: \(compared) with a power of e, \(same) without")
        #expect(compared > 500 && same > 500)
    }

    private static func withExponentials(_ structure: Structure) -> Structure {
        switch structure {
        case .whole, .decimal, .name, .constant: structure
        case .operation(let head, let held): .operation(head, held.map(withExponentials))
        case .function(let name, let held):
            .function(name.text == "sin" && held.count == 1 ? exponential : name, held.map(withExponentials))
        case .matrix(let rows): .matrix(rows.map { $0.map(withExponentials) })
        }
    }

    @Test func aStructureAtItsBoundsIsWorkedOnASmallStackAndIsNeverRefusedForIt() throws {
        let deep = (1..<Structure.maximumDepth).reduce(Structure.name(Name("x")!)) { held, _ in
            .function(Self.exponential, [held])
        }
        #expect(throws: Never.self) { try deep.checkBounds() }
        #expect(SmallStack.run { deep.withPowersOfE != deep })
        #expect(throws: Never.self) { try deep.withPowersOfE.checkBounds() }
        // Each power has a part more than the function, which may be one too many.
        let many = Structure.operation(
            .add, Array(repeating: .function(Self.exponential, [.minusOne]), count: Structure.maximumNodes / 2 - 1))
        #expect(throws: Never.self) { try many.checkBounds() }
        #expect(many.withPowersOfE == many)
    }
}
