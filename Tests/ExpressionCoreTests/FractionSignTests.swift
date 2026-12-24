import TestSupport
import Testing

@testable import ExpressionCore

/// A fraction whose top has a sign is drawn with the minus before it, and
/// read aloud so; the rule that says which keeps every value.
struct FractionSignTests {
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
        // A term of a sum, after the first and first, and a fraction alone.
        Case(
            #"["add",["div",1,3],["div",["mul",-2,"x"],3]]"#, "@frac(1;3)-@frac(2x;3)",
            "1 over 3 minus start fraction, 2 x, over 3, end fraction"
        ),
        Case(
            #"["add",["div",["mul",-2,"x"],3],["div",1,3]]"#, "-@frac(2x;3)+@frac(1;3)",
            "negative start fraction, 2 x, over 3, end fraction plus 1 over 3"
        ),
        Case(#"["div",["mul",-1,"x"],2]"#, "-@frac(x;2)", "negative x over 2"),
        Case(#"["div",-1,3]"#, "-@frac(1;3)", "negative 1 over 3"),
        Case(#"["div",["decimal",-15,1],"x"]"#, "-@frac(1.5;x)", "negative 1 point 5 over x"),
        Case(#"["add","x",["div",-1,3]]"#, "x-@frac(1;3)", "x minus 1 over 3"),
        Case(
            #"["eq","y",["div",["mul",-2,"x"],3]]"#, "y=-@frac(2x;3)",
            "y equals negative start fraction, 2 x, over 3, end fraction"
        ),
        Case(#"["lt","y",["div",["mul",-1,"x"],2]]"#, "y<-@frac(x;2)", "y is less than negative x over 2"),
        // In a slot of its own.
        Case(
            #"["pow",2,["div",["mul",-1,"x"],2]]"#, "@pow(2;-@frac(x;2))", "2 to the power negative x over 2, end power"
        ),
        Case(
            #"["mul",3,["pow",["div",-1,2],2]]"#, "3*@pow(-@frac(1;2);2)",
            "3 times open bracket negative 1 over 2 close bracket squared"
        ),
        Case(
            #"["sin",["div",["mul",-1,"x"],2]]"#, "@sin(-@frac(x;2))",
            "sine of open bracket negative x over 2 close bracket"
        ),
        // A sum that is negated whole is a top with no sign.
        Case(
            #"["div",["mul",-1,["add","x",1]],2]"#, "-@frac(x+1;2)",
            "negative start fraction, x plus 1, over 2, end fraction"
        ),
        Case(
            #"["div",["div",-1,"x"],2]"#, "-@frac(@frac(1;x);2)",
            "negative start fraction, 1 over x, over 2, end fraction"
        ),
        // From the engine as −1 times the fraction, it is drawn the same.
        Case(
            #"["mul",-1,["div",["mul",2,"x"],3]]"#, "-@frac(2x;3)", "negative start fraction, 2 x, over 3, end fraction"
        ),
        // As they were: a top that is a sum, a sign on the bottom, and a
        // fraction that is a factor or before a factorial's mark.
        Case(#"["div",["add",-1,"x"],2]"#, "@frac(-1+x;2)", "start fraction, negative 1 plus x, over 2, end fraction"),
        Case(
            #"["div",["mul",-1,"x"],-2]"#, "@frac(-x;-2)", "start fraction, negative x, over negative 2, end fraction"),
        Case(#"["div","x",-2]"#, "@frac(x;-2)", "x over negative 2"),
        Case(#"["mul",2,["div",-1,2]]"#, "2@frac(-1;2)", "2 negative 1 over 2"),
        Case(#"["factorial",["div",-1,2]]"#, "@frac(-1;2)!", "open bracket negative 1 over 2 close bracket factorial"),
    ]

    private static func structure(_ text: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(text))
    }

    @Test func aFractionsSignIsDrawnAndSpokenBeforeIt() throws {
        for example in Self.cases {
            let structure = try Self.structure(example.structure)
            let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
            #expect(TreeNotation.text(tree) == example.row, "\(example.structure)")
            #expect(tree.spokenForm() == example.spoken, "\(example.structure)")
            #expect(try tree.read() == structure.withSignsBeforeFractions, "\(example.structure)")
        }
    }

    @Test func movingAFractionsSignIsDoneOnce() {
        for seed in UInt64(1)...4_000 {
            var generator = StructureGenerator(seed: seed)
            let ruled = generator.line().withSignsBeforeFractions
            #expect(ruled.withSignsBeforeFractions == ruled, "seed \(seed)")
        }
    }

    @Test func movingAFractionsSignKeepsTheValue() throws {
        var (compared, without) = (0, 0)
        for seed in UInt64(1)...8_000 {
            var random = SeededGenerator(seed: seed)
            let structure = Self.arithmetic(depth: 3, &random)
            let ruled = structure.withSignsBeforeFractions
            guard ruled != structure else { continue }
            // One divided by 0 has no value either way.
            guard let value = try? structure.exactValue() else {
                #expect((try? ruled.exactValue()) == nil, "seed \(seed)")
                without += 1
                continue
            }
            #expect(try ruled.exactValue() == value, "seed \(seed)")
            compared += 1
        }
        print("FractionSignTests: \(compared) values compared, \(without) with none")
        #expect(compared > 1_000)
    }

    /// Whole numbers and decimals of either sign, 0 among them, added,
    /// multiplied, divided and squared.
    private static func arithmetic(depth: Int, _ random: inout SeededGenerator) -> Structure {
        let kind = depth == 0 ? 0 : Int.random(in: 0...6, using: &random)
        guard kind > 0 else {
            let digit = Int.random(in: 0..<20, using: &random) == 0 ? 0 : Int.random(in: 1...9, using: &random)
            let size = WholeNumber(digits: "\(digit)", isNegative: Bool.random(using: &random))!
            return Int.random(in: 0..<5, using: &random) == 0 ? .decimal(size, scale: 1) : .whole(size)
        }
        let items = (0..<Int.random(in: 2...3, using: &random)).map { _ in arithmetic(depth: depth - 1, &random) }
        switch kind {
        case 1: return .operation(.add, items)
        case 2: return .operation(.mul, items)
        case 3: return .operation(.mul, [.minusOne] + items)
        case 4: return .operation(.pow, [items[0], .whole(WholeNumber(digits: "2")!)])
        default: return .operation(.div, [items[0], items[1]])
        }
    }

    @Test func aStructureAtItsDepthBoundIsAsItWasOnASmallStack() throws {
        let two = Structure.whole(WholeNumber(digits: "2")!)
        let deep = (1..<Structure.maximumDepth).reduce(Structure.minusOne) { top, _ in .operation(.div, [top, two]) }
        #expect(throws: Never.self) { try deep.checkBounds() }
        #expect(SmallStack.run { deep.withSignsBeforeFractions == deep })
        guard case .operation(.div, let held) = deep else { return }
        #expect(SmallStack.run { held[0].withSignsBeforeFractions != held[0] })
    }
}
