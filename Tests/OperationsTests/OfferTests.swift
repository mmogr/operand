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

    @Test func aSumInOneNameIsOfferedWhatAppliesToAnyExpressionAndSeries() throws {
        #expect(
            try badges(#"["add",["pow","x",2],1]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by x", "Integrate by x", "Series in x",
                "Substitute for x",
            ])
    }

    @Test func anOperationThatTakesAVariableIsOfferedOnceForEachFreeNameInTheOrderTheyFirstAppear() throws {
        #expect(try badges(#"["eq",["add",["mul",2,"y"],["mul",3,"x"]],8]"#) == ["Solve for y", "Solve for x"])
        #expect(
            try badges(#"["mul","b",["sin","a"],"b"]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by b", "Differentiate by a", "Integrate by b",
                "Integrate by a", "Series in b", "Series in a", "Substitute for b", "Substitute for a",
            ])
        #expect(
            try offers(#"["eq","y","x"]"#).map(\.arguments) == [
                [try Spelt.structure(#""y""#)], [try Spelt.structure(#""x""#)],
            ])
    }

    @Test func approximateIsOfferedFirstWhereNoNameIsFreeAndAsksForTenSignificantDigits() throws {
        #expect(try badges(#"["div",1,3]"#) == ["Approximate", "Simplify", "Expand", "Factor"])
        #expect(try badges(#"["constant","pi"]"#) == ["Approximate"])
        #expect(try badges(#"["sqrt",2]"#).first == "Approximate")
        let offer = try #require(try offers(#"["sqrt",2]"#).first)
        let ten = try Spelt.structure("10")
        #expect(offer.operation == .approximate && offer.arguments == [ten])
    }

    @Test func aNumberOrANameAloneIsOfferedOnlyWhatChangesIt() throws {
        #expect(try badges("12").isEmpty)
        #expect(try badges(#"["decimal",15,1]"#).isEmpty)
        #expect(try badges(#""x""#) == ["Differentiate by x", "Integrate by x", "Substitute for x"])
    }

    @Test func anEquationIsOfferedOnlySolveAndOnlyForAFreeName() throws {
        #expect(try badges(#"["eq",["add","x",1],3]"#) == ["Solve for x"])
        #expect(try badges(#"["eq",["add",1,1],2]"#).isEmpty)
    }

    /// Its own row, and nothing else: a side of one is an expression, and
    /// is offered what any other is.
    @Test func anInequalityIsOfferedNothingAndASentenceSaysSo() throws {
        for head in ["lt", "gt", "le", "ge"] {
            let inequality = #"["\#(head)","y",["add","x",1]]"#
            #expect(try offers(inequality).isEmpty, "\(head)")
            let line = try #require(try Spelt.line(inequality))
            #expect(OperationTable.sentence(for: line) == "An inequality is kept as it is typed.")
            let side = try #require(Spelt.path(inequality).first)
            #expect(OperationTable.offers(for: side).map(\.badge).contains("Differentiate by y"))
            #expect(OperationTable.sentence(for: side) == nil)
        }
        for other in [#"["eq","x",3]"#, #"["tuple",1,2]"#, "12"] {
            #expect(OperationTable.sentence(for: try #require(try Spelt.line(other))) == nil)
        }
    }

    /// The whole of each, and a side of a chain is an expression, as an
    /// inequality's is. A row of a system is offered what it would be on a line of
    /// its own: an equation Solve, as an item of a tuple is.
    @Test func aChainAndASystemWithOneAreOfferedNothingAndASentenceSaysSo() throws {
        let chain = #"["le",["lt",0,"x"],3]"#
        #expect(try offers(chain).isEmpty)
        let ofAChain = "An inequality is kept as it is typed."
        #expect(OperationTable.sentence(for: try #require(try Spelt.line(chain))) == ofAChain)
        let system = #"["system",["eq",["add","x","y"],3],\#(chain)]"#
        #expect(try offers(system).isEmpty)
        let line = try #require(try Spelt.line(system))
        #expect(OperationTable.sentence(for: line) == "A brace with an inequality is not solved.")
        let tree = try ExpressionTree(writing: try Spelt.structure(system), ids: IdentitySource())
        let id = tree.root.nodes[0].id
        let rows = try (0..<2).map { row in
            try #require(tree.path(from: Cursor(slot: .slot(.row(row), template: id), offset: 1)).dropLast().last)
        }
        #expect(rows.map(\.name) == ["row", "row"])
        #expect(OperationTable.offers(for: rows[0]).map(\.badge) == ["Solve for x", "Solve for y"])
        #expect(OperationTable.offers(for: rows[1]).isEmpty)
        #expect(rows.map { OperationTable.sentence(for: $0) } == [nil, ofAChain])
    }

    /// Nothing but Solve, once for what the rule picks, and by a list where that is more
    /// than one name.
    @Test func aSystemOfEquationsIsOfferedSolveAloneForWhatItIsSolvedFor() throws {
        let system = #"["system",["eq",["add","x","y"],"s"],["eq",["add","x",["mul",-1,"y"]],"d"]]"#
        let offer = try #require(try offers(system).first)
        #expect(try offers(system).count == 1 && offer.badge == "Solve for x and y" && offer.operation == .solve)
        #expect(offer.arguments == [try Spelt.structure(#"["list","x","y"]"#)])
        let line = try #require(try Spelt.line(system))
        #expect(OperationTable.sentence(for: line) == nil)
        let known = Set(SystemToSolve.names("x s"))
        #expect(OperationTable.offers(for: line, besides: known).map(\.badge) == ["Solve for y and d"])
        let one = try offers(#"["system",["eq","x",1],["eq","x",2]]"#)
        let name = try Spelt.structure(#""x""#)
        #expect(one.map(\.badge) == ["Solve for x"] && one.first?.arguments == [name])
    }

    /// A letter that is not in it, or that is a number, is no unknown of it.
    @Test func aSystemCanBeSolvedForAnyOfItsLetters() throws {
        let system = try Spelt.structure(#"["system",["eq","y",["add",["mul","m","x"],"c"]],["eq","y",0]]"#)
        func badge(_ letters: String, above: String = "") -> String? {
            OperationTable.offer(
                toSolve: system, for: Set(SystemToSolve.names(letters)), besides: Set(SystemToSolve.names(above)))?
                .badge
        }
        #expect(badge("c") == "Solve for c" && badge("c m y") == "Solve for y, m and c")
        #expect(badge("") == nil && badge("x w") == nil && badge("x y", above: "x") == nil)
        #expect(OperationTable.offer(toSolve: try Spelt.structure(#"["eq","x","y"]"#), for: [Name("x")!]) == nil)
    }

    @Test func aSystemWithNoLetterToFindSaysSo() throws {
        let numbers = try #require(try Spelt.line(#"["system",["eq",1,1],["eq",2,3]]"#))
        #expect(OperationTable.offers(for: numbers).isEmpty)
        #expect(OperationTable.sentence(for: numbers) == "There is no letter here to solve for.")
        let known = try #require(try Spelt.line(#"["system",["eq","x",1],["eq","x","y"]]"#))
        #expect(
            OperationTable.sentence(for: known, besides: Set(SystemToSolve.names("x y")))
                == "Every letter here has a value above.")
    }

    @Test func aQuotientIsOfferedPartialFractionsOnceForEachFreeNameAndNothingElseIs() throws {
        #expect(
            try badges(#"["div",1,["add",["pow","x",2],["mul",-1,"a"]]]"#) == [
                "Simplify", "Expand", "Factor", "Partial fractions in x", "Partial fractions in a",
                "Differentiate by x", "Differentiate by a", "Integrate by x", "Integrate by a", "Series in x",
                "Series in a", "Substitute for x", "Substitute for a",
            ])
        #expect(
            try offers(#"["div",1,"x"]"#).filter { $0.operation == .partialFractions }.map(\.arguments) == [
                [try Spelt.structure(#""x""#)]
            ])
        #expect(!(try badges(#"["mul","x",["div",1,"y"]]"#)).contains { $0.hasPrefix("Partial fractions") })
        #expect(!(try badges(#"["pow",["add","x",1],-1]"#)).contains { $0.hasPrefix("Partial fractions") })
        #expect(!(try badges(#"["div",1,3]"#)).contains { $0.hasPrefix("Partial fractions") })
    }

    @Test func aLimitASumOrAProductIsOfferedTheOperationThatWorksItOut() throws {
        #expect(try badges(#"["limit",["div",["sin","x"],"x"],"x",0]"#).contains("Limit"))
        // From one side it is a limit as much, and its variable is its own.
        for head in ["limit-left", "limit-right"] {
            let offered = try badges(#"["\#(head)",["div","a","x"],"x",0]"#)
            #expect(offered.contains("Limit") && offered.contains("Substitute for a"), "\(head)")
            #expect(!offered.contains("Substitute for x") && !offered.contains("Sum"), "\(head)")
        }
        #expect(try badges(#"["sum","k","k",1,"n"]"#).filter { ["Limit", "Sum", "Product"].contains($0) } == ["Sum"])
        #expect(
            try badges(#"["product","k","k",1,"n"]"#).filter { ["Limit", "Sum", "Product"].contains($0) } == ["Product"]
        )
        #expect(
            try badges(#"["add",["sum","k","k",1,"n"],1]"#).allSatisfy { !["Limit", "Sum", "Product"].contains($0) })
    }

    @Test func seriesIsOfferedOnceForEachFreeNameAndAsksForTheSixthPower() throws {
        let series = try offers(#"["exp",["mul","a","x"]]"#).filter { $0.operation == .series }
        #expect(series.map(\.badge) == ["Series in a", "Series in x"])
        let six = try Spelt.structure("6")
        #expect(
            series.map(\.arguments) == [[try Spelt.structure(#""a""#), six], [try Spelt.structure(#""x""#), six]])
        #expect(try offers(#""x""#).allSatisfy { $0.operation != .series })
    }

    @Test func substituteIsOfferedOnceForEachFreeNameAndAsksForItsReplacement() throws {
        let offered = try offers(#"["add",["mul","a","x"],["sum","k","k",1,3]]"#)
        let substitute = offered.filter { $0.operation == .substitute }
        #expect(substitute.map(\.badge) == ["Substitute for a", "Substitute for x"])
        #expect(substitute.map(\.replacing) == [Name("a"), Name("x")])
        #expect(substitute.map(\.arguments) == [[try Spelt.structure(#""a""#)], [try Spelt.structure(#""x""#)]])
        #expect(offered.allSatisfy { ($0.replacing != nil) == ($0.operation == .substitute) })
        for expression in [#"["eq","x",2]"#, "12", #"["add",1,2]"#, #"["matrix",["x",1]]"#] {
            #expect(try offers(expression).allSatisfy { $0.operation != .substitute }, "\(expression)")
        }
    }

    @Test func aSquareMatrixIsOfferedEveryMatrixOperationAndAnyOtherOnlyThoseOfAnyShape() throws {
        #expect(
            try badges(#"["matrix",[1,2],[3,4]]"#) == [
                "Determinant", "Inverse", "Transpose", "Eigenvalues", "Row reduce",
            ])
        #expect(try badges(#"["matrix",[1,2,3],[4,5,6]]"#) == ["Transpose", "Row reduce"])
        #expect(try offers(#"["matrix",["a","b"],["c","d"]]"#).allSatisfy(\.arguments.isEmpty))
    }

    @Test func aSumOrAProductOfMatricesIsOfferedTheOrdinaryOperations() throws {
        let product = #"["mul",["matrix",[1,2],[3,4]],["matrix",[0,1],[1,0]]]"#
        #expect(try badges(product).prefix(3) == ["Simplify", "Expand", "Factor"])
        #expect(try badges(product).allSatisfy { !["Determinant", "Inverse", "Transpose"].contains($0) })
    }

    @Test func aDefinitionOrATupleIsOfferedNothing() throws {
        #expect(try badges(#"["define","a",["add","x",1]]"#).isEmpty)
        #expect(try badges(#"["tuple","x",1]"#).isEmpty)
    }

    @Test func aBoundVariableIsNotOffered() throws {
        #expect(
            try badges(#"["sum","k","k",1,"n"]"#) == [
                "Simplify", "Expand", "Factor", "Differentiate by n", "Integrate by n", "Sum", "Series in n",
                "Substitute for n",
            ])
        #expect(try badges(#"["integral","x","x",0,1]"#).first == "Approximate")
        #expect(
            try badges(#"["integral","x","x"]"#).suffix(4) == [
                "Differentiate by x", "Integrate by x", "Series in x", "Substitute for x",
            ])
    }

    @Test func aPartOfALineIsOfferedWhatAppliesToItsMeaning() throws {
        let path = try Spelt.path(#"["eq",["add",["mul",2,"x"],3],7]"#)
        let side = try #require(path.first { $0.name == "left side" })
        #expect(
            OperationTable.offers(for: side).map(\.badge) == [
                "Simplify", "Expand", "Factor", "Differentiate by x", "Integrate by x", "Series in x",
                "Substitute for x",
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
                "Integrate by b", "Integrate by a", "Integrate by c", "Series in b", "Series in a", "Series in c",
                "Substitute for b", "Substitute for a", "Substitute for c",
            ])
    }
}
