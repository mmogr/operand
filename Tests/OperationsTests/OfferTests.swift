import ExpressionCore
import Testing

@testable import Operations

/// The badges a selection is offered: which operations apply to its
/// meaning, in what order, and with what arguments and text.
struct OfferTests {
    /// The badges offered on the whole line that writes `expression`.
    private func offers(_ expression: String) throws -> [Offer] {
        let line = try Spelt.line(expression)
        return OperationTable.offers(for: try #require(line))
    }

    private func badges(_ expression: String) throws -> [String] {
        try offers(expression).map(\.badge)
    }

    @Test func anExpressionInOneNameIsOfferedEachOperationButSolveAndApproximate() throws {
        #expect(
            try badges(#"["add",["pow","x",2],1]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by x", "Integrate by x",
            ])
    }

    @Test func anOperationThatTakesAVariableIsOfferedOnceForEachFreeNameInTheOrderTheyFirstAppear() throws {
        #expect(try badges(#"["eq",["add",["mul",2,"y"],["mul",3,"x"]],8]"#) == ["Solve for y", "Solve for x"])
        #expect(
            try badges(#"["mul","b",["sin","a"],"b"]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by b", "Differentiate by a", "Integrate by b",
                "Integrate by a",
            ])
        #expect(
            try offers(#"["eq","y","x"]"#).map(\.arguments) == [
                [try Spelt.structure(#""y""#)], [try Spelt.structure(#""x""#)],
            ])
    }

    @Test func approximateIsOfferedWhereNoNameIsFreeAndAsksForTenSignificantDigits() throws {
        #expect(try badges(#"["div",1,3]"#) == ["Simplify", "Expand", "Factor", "Approximate"])
        #expect(try badges(#"["constant","pi"]"#) == ["Approximate"])
        #expect(try badges(#"["sqrt",2]"#).last == "Approximate")
        let offer = try #require(try offers(#"["sqrt",2]"#).last)
        let ten = try Spelt.structure("10")
        #expect(offer.operation == .approximate && offer.arguments == [ten])
    }

    @Test func aNumberOrANameAloneIsOfferedOnlyWhatChangesIt() throws {
        #expect(try badges("12").isEmpty)
        #expect(try badges(#"["decimal",15,1]"#).isEmpty)
        #expect(try badges(#""x""#) == ["Differentiate by x", "Integrate by x"])
    }

    @Test func anEquationIsOfferedOnlySolveAndOnlyForAFreeName() throws {
        #expect(try badges(#"["eq",["add","x",1],3]"#) == ["Solve for x"])
        #expect(try badges(#"["eq",["add",1,1],2]"#).isEmpty)
    }

    @Test func aQuotientIsOfferedPartialFractionsOnceForEachFreeNameAndNothingElseIs() throws {
        #expect(
            try badges(#"["div",1,["add",["pow","x",2],["mul",-1,"a"]]]"#) == [
                "Simplify", "Expand", "Factor", "Partial fractions in x", "Partial fractions in a",
                "Differentiate by x", "Differentiate by a", "Integrate by x", "Integrate by a",
            ])
        #expect(
            try offers(#"["div",1,"x"]"#).filter { $0.operation == .partialFractions }.map(\.arguments) == [
                [try Spelt.structure(#""x""#)]
            ])
        #expect(!(try badges(#"["mul","x",["div",1,"y"]]"#)).contains { $0.hasPrefix("Partial fractions") })
        #expect(!(try badges(#"["pow",["add","x",1],-1]"#)).contains { $0.hasPrefix("Partial fractions") })
        #expect(!(try badges(#"["div",1,3]"#)).contains { $0.hasPrefix("Partial fractions") })
    }

    @Test func substituteIsOfferedOnNoSelectionAsNoneGivesItsReplacement() throws {
        for expression in [#""x""#, #"["add",["pow","x",2],1]"#, #"["div",1,"x"]"#, #"["eq","x",2]"#, "12"] {
            #expect(try offers(expression).allSatisfy { $0.operation != .substitute }, "\(expression)")
        }
    }

    @Test func aDefinitionOrATupleIsOfferedNothing() throws {
        #expect(try badges(#"["define","a",["add","x",1]]"#).isEmpty)
        #expect(try badges(#"["tuple","x",1]"#).isEmpty)
    }

    @Test func aBoundVariableIsNotOffered() throws {
        #expect(
            try badges(#"["sum","k","k",1,"n"]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by n", "Integrate by n",
            ])
        #expect(try badges(#"["integral","x","x",0,1]"#).last == "Approximate")
        #expect(try badges(#"["integral","x","x"]"#).suffix(2) == ["Differentiate by x", "Integrate by x"])
    }

    @Test func aPartOfALineIsOfferedWhatAppliesToItsMeaning() throws {
        let path = try Spelt.path(#"["eq",["add",["mul",2,"x"],3],7]"#)
        let side = try #require(path.first { $0.name == "left side" })
        #expect(
            OperationTable.offers(for: side).map(\.badge) == [
                "Simplify", "Expand", "Factor", "Differentiate by x", "Integrate by x",
            ])
        #expect(OperationTable.offers(for: try #require(path.last)).map(\.badge) == ["Solve for x"])
    }

    @Test func aSelectionWithNoMeaningIsOfferedNothing() throws {
        let tree = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .digit(Digit(1)!)), Node(id: NodeID(2), kind: .plus)]))
        let line = try #require(tree.path(from: Selection(slot: .root, range: 0..<2)).last)
        #expect(line.meaning == nil)
        #expect(OperationTable.offers(for: line).isEmpty)
    }

    @Test func badgesComeInTheTablesOrderAndThenTheOrderTheNamesFirstAppear() throws {
        #expect(
            try badges(#"["add",["mul","b","a"],"c"]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by b", "Differentiate by a", "Differentiate by c",
                "Integrate by b", "Integrate by a", "Integrate by c",
            ])
    }
}
