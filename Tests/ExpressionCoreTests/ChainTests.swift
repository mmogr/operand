import Testing

@testable import ExpressionCore

/// A chain, and that a system or a chain drawn at random is read back, from the
/// line written and from the bytes saved, as the same tree with the same places.
struct ChainTests {
    private func side(_ text: String) -> Structure {
        WholeNumber(digits: text).map(Structure.whole) ?? .name(Name(text)!)
    }

    @Test func twoSignsThatPointOneWayMakeAChainAndNoOthersDo() throws {
        for first in Comparison.allCases {
            for second in Comparison.allCases {
                let tree = try TreeNotation.tree("0\(first.sign)x\(second.sign)3")
                let chain = (try? tree.read())?.chain
                let isOneWay = "<≤".contains(first.sign) == "<≤".contains(second.sign)
                #expect((chain != nil) == isOneWay, "\(first) \(second)")
                #expect(tree.holdsASystemOrAChain == isOneWay, "\(first) \(second)")
                guard let chain else { continue }
                #expect(chain.signs == [first, second])
                #expect(chain.sides == ["0", "x", "3"].map(side))
            }
        }
    }

    @Test func onlyAChainIsTakenForOne() throws {
        for (structure, isAChain) in [
            (#"["le",["lt",0,"x"],3]"#, true), (#"["lt",0,"x"]"#, false), (#"["eq",["lt",0,"x"],3]"#, false),
            (#"["lt",["gt",0,"x"],3]"#, false), (#"["lt",0,["lt","x",3]]"#, false),
            (#"["lt",["lt",["lt",0,"x"],"y"],3]"#, false), (#"["add",["lt",0,"x"],3]"#, false),
        ] {
            let read = try Structure(encoded: StructureCodingTests.wrapped(structure))
            #expect((read.chain != nil) == isAChain, "\(structure)")
        }
    }

    /// A line whose signs are a chain's is held as one before its sides are typed,
    /// and a system wherever it stands.
    @Test func whatALineHoldsIsKnownWhetherOrNotItReads() throws {
        for line in ["0<x<", "<<", "≥>", "@sys(;)", "2+@sys(x=1;y=2)", "@frac(@sys(;);)", "@br(1,2)<x<3"] {
            #expect(try TreeNotation.tree(line).holdsASystemOrAChain, "\(line)")
        }
        for line in ["", "x<1", "0<x>1", "0<x<1<2", "0<x=1", "a:=0<x<1", "@br(0<x<1)", "@frac(0<x<1;2)", "x=1=2"] {
            #expect(try !TreeNotation.tree(line).holdsASystemOrAChain, "\(line)")
        }
    }

    @Test func eachSystemAndChainDrawnAtRandomIsReadBackAsItWasWrittenAndSaved() throws {
        var (chains, systems) = (0, 0)
        for seed in UInt64(1)...1_000 {
            var generator = StructureGenerator(seed: seed)
            let structure = seed.isMultiple(of: 2) ? generator.system() : generator.relation()
            guard let tree = try? ExpressionTree(writing: structure, ids: IdentitySource()) else { continue }
            if structure.chain != nil { chains += 1 }
            if tree.root.system != nil { systems += 1 }
            let read = try tree.read()
            #expect(read == structure.withSignsBeforeFractions, "seed \(seed): \(TreeNotation.text(tree))")
            #expect(try Structure(encoded: read.encoded()) == read, "seed \(seed)")
            let again = try ExpressionTree(writing: read, ids: IdentitySource())
            #expect(again == tree && again.places == tree.places, "seed \(seed): \(TreeNotation.text(tree))")
            let saved = try ExpressionTree(encoded: tree.encoded)
            #expect(saved == tree && saved.places == tree.places, "seed \(seed)")
        }
        #expect(chains > 100 && systems > 400, "\(chains) chains, \(systems) systems")
    }

    @Test func whatIsNoRowOfASystemIsNotWritten() throws {
        func refusal(_ text: String) throws -> WritingRefusal? {
            let structure = try Structure(encoded: StructureCodingTests.wrapped(text))
            do throws(WritingRefusal) {
                _ = try ExpressionTree(writing: structure, ids: IdentitySource())
                return nil
            } catch {
                return error
            }
        }
        let row = #"["eq","x",1]"#
        #expect(try refusal(#"["system",\#(row),\#(row)]"#) == nil)
        #expect(try refusal(#"["system",\#(row),"x"]"#) == .rowWithoutARelation)
        #expect(try refusal(#"["system",\#(row),["define","a",2]]"#) == .rowWithoutARelation)
        #expect(try refusal(#"["system",\#(row),["system",\#(row),\#(row)]]"#) == .rowWithoutARelation)
        #expect(try refusal(#"["add",1,["system",\#(row),\#(row)]]"#) == .systemNotWhole)
        #expect(try refusal(#"["define","a",["system",\#(row),\#(row)]]"#) == .systemNotWhole)
        #expect(try refusal(#"["lt",["gt",1,"x"],3]"#) == .relationInsideASlot)
        #expect(try refusal(#"["lt",1,["lt","x",3]]"#) == .relationInsideASlot)
        #expect(try refusal(#"["add",["lt",["lt",1,"x"],3],1]"#) == .relationInsideASlot)
        let rows = Array(repeating: row, count: 11).joined(separator: ",")
        #expect(try refusal(#"["system",\#(rows)]"#) == .tooLarge)
    }
}
