import ExpressionCore
import Testing

@testable import Operations

/// The size that the matrices beside a letter give it, and what is offered then.
struct MatrixLettersTests {
    private static let two = #"["matrix",[1,2],[3,4]]"#, wide = #"["matrix",[1,2,3],[4,5,6]]"#
    private static let column = #"["matrix",[1],[2]]"#

    private static func offers(_ equation: String, above: Set<Name> = [], read: String? = nil) throws -> [Offer] {
        let level = try #require(try Spelt.line(equation))
        return OperationTable.offers(for: level, besides: above, read: try read.map(Spelt.structure))
    }

    private static func badges(_ left: String, _ right: String) throws -> [String] {
        try offers(#"["eq",\#(left),\#(right)]"#).map(\.badge)
    }

    @Test func theSizeIsTheOneThatEachFormOfEquationGives() throws {
        // A number may be there too in each: 2 in A·X = B where B is 2·A.
        let square = ["Solve for matrix X (2 × 2)", "Solve for X"]
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, Self.two) == square)
        #expect(try Self.badges(#"["mul","X",\#(Self.two)]"#, Self.two) == square)
        let between = #"["add",["mul",\#(Self.two),"X",\#(Self.two)],\#(Self.two)]"#
        #expect(try Self.badges(between, Self.two) == square)
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, #"["mul","X",\#(Self.two)]"#) == square)
        #expect(try Self.badges(#"["mul",\#(Self.wide),"X"]"#, Self.two) == ["Solve for matrix X (3 × 2)"])
        #expect(try Self.badges(#"["mul","X",\#(Self.wide)]"#, Self.wide) == square)
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, Self.column) == ["Solve for matrix X (2 × 1)"])
        #expect(try Self.badges(#"["mul",["pow",\#(Self.two),-1],"X"]"#, Self.column) == ["Solve for matrix X (2 × 1)"])
        #expect(try Self.badges(#"["add",["div","X",2],["mul",-3,"X"]]"#, Self.wide) == ["Solve for matrix X (2 × 3)"])
        // Both are found from one of them, as what has a power is square.
        #expect(
            try Self.badges(#"["mul",["pow","X",2],\#(Self.column)]"#, Self.column).last == "Solve for matrix X (2 × 2)"
        )
        let offer = try #require(try Self.offers(#"["eq",["mul",\#(Self.wide),"X"],\#(Self.two)]"#).first)
        #expect(try offer.operation == .solve && offer.arguments == [Spelt.structure(#"["matrix-of","X",3,2]"#)])
    }

    /// The number is first where the matrix would have entries left free.
    @Test func aLetterThatMayBeANumberOrAMatrixIsOfferedAsEach() throws {
        let six = #"["matrix",[3],[6]]"#
        #expect(try Self.badges(#"["mul","X",\#(Self.column)]"#, six) == ["Solve for X", "Solve for matrix X (2 × 2)"])
        #expect(
            try Self.badges(#"["mul","X",\#(Self.two)]"#, Self.two) == ["Solve for matrix X (2 × 2)", "Solve for X"])
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, six) == ["Solve for matrix X (2 × 1)"])
        #expect(try Self.badges(#"["add","X",\#(Self.column)]"#, six) == ["Solve for matrix X (2 × 1)"])
        // Two such equations have as many entries as the matrix.
        let one = #"["eq",["mul","X",\#(Self.column)],\#(six)]"#
        let other = #"["eq",["mul","X",\#(six)],\#(six)]"#
        #expect(
            try Self.offers(#"["system",\#(one),\#(other)]"#).map(\.badge)
                == ["Solve for matrix X (2 × 2)", "Solve for X"])
    }

    @Test func whereTheOthersDoNotFixTheSizeNothingIsOffered() throws {
        // How many columns it has is not said, and then how many rows.
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, "0").isEmpty)
        #expect(try Self.badges(#"["mul","X",\#(Self.two)]"#, #""X""#).isEmpty)
        #expect(try Self.offers(#"["system",["eq",["mul",\#(Self.two),"X"],0],["eq","X","X"]]"#).isEmpty)
    }

    @Test func whatIsSaidWhereNothingIsOfferedIsWhy() throws {
        func said(_ equation: String, above: Set<Name> = []) throws -> String? {
            OperationTable.sentence(for: try #require(try Spelt.line(equation)), besides: above)
        }
        let open = #"["eq",["mul",\#(Self.two),"X"],0]"#
        #expect(try said(open) == "The other matrices do not say what size X is.")
        #expect(try said(#"["eq",["mul",\#(Self.two),"X"],\#(Self.two)]"#) == nil)
        #expect(try said(#"["eq",["mul",2,"x"],6]"#) == nil)
        let known = Set(["x", "X"].compactMap { Name($0) })
        #expect(try said(#"["eq",["mul",2,"x"],6]"#, above: known) == Said.everyLetterHasAValue)
        #expect(try said(open, above: known) == Said.everyLetterHasAValue)
    }

    /// It is one, as any letter in an equation is, where it does not fit as a matrix.
    @Test func aLetterThatIsNoMatrixIsSolvedForAsANumber() throws {
        let number = ["Solve for X"]
        #expect(try Self.badges(#"["mul",2,"X"]"#, "6") == number)
        // The sizes do not fit.
        #expect(
            try Self.badges(#"["mul",\#(Self.two),"X"]"#, Self.wide.replacing("[4,5,6]", with: "[4,5,6],[7,8,9]"))
                == number)
        #expect(try Self.badges(#"["add",["mul",\#(Self.two),"X"],1]"#, Self.two) == number)
        #expect(try Self.badges(#"["mul",["matrix",["X",1],[1,"X"]],\#(Self.two)]"#, Self.two) == number)
        #expect(try Self.badges(#"["sin","X"]"#, Self.two) == number)
        // One row and one column are a number, where one fits.
        #expect(try Self.badges(#"["mul","X",["matrix",[1,2]]]"#, #"["matrix",[3,6]]"#) == number)
        #expect(
            try Self.badges(#""X""#, #"["mul",["matrix",[1,2]],["matrix",[3],[4]]]"#) == ["Solve for matrix X (1 × 1)"])
        #expect(try Self.badges(#"["mul",\#(Self.two),"x"]"#, Self.two) == ["Solve for x"])
    }

    /// What a is in A·X = a·B is not asked, as X would be taken for a number.
    @Test func aNumberIsNotSolvedForBesideALetterThatIsSoonerAMatrix() throws {
        let square = ["Solve for matrix X (2 × 2)", "Solve for X"]
        #expect(try Self.badges(#"["mul",\#(Self.two),"X"]"#, #"["mul","a",\#(Self.two)]"#) == square)
        #expect(
            try Self.badges(#"["mul",\#(Self.two),"X"]"#, #"["mul","a",\#(Self.column)]"#)
                == ["Solve for matrix X (2 × 1)"])
        // Nor beside one of no fixed size.
        let open = try #require(try Spelt.line(#"["eq",["mul","a",\#(Self.two),"X"],0]"#))
        #expect(OperationTable.offers(for: open).isEmpty)
        let name = try #require(Name("X"))
        #expect(OperationTable.sentence(for: open) == Said.sizeIsNotFixed(name))
        // Beside a letter that is sooner a number it is.
        #expect(
            try Self.badges(#"["mul","K",\#(Self.column)]"#, #"["matrix",["a"],[6]]"#)
                == ["Solve for K", "Solve for matrix K (2 × 2)", "Solve for a"])
        // With a value above, X is no letter to find, and a is.
        let equation = #"["eq",["mul",\#(Self.two),"X"],["mul","a",\#(Self.two)]]"#
        #expect(try Self.offers(equation, above: [name]).map(\.badge) == ["Solve for a"])
    }

    /// A and B are what lines above say they are: what is offered goes by their sizes.
    @Test func theSizesAreThoseOfTheLettersWithValuesAbove() throws {
        let named = #"["eq",["mul","A","X"],"B"]"#
        let above = Set(["A", "B"].compactMap { Name($0) })
        let read = #"["eq",["mul",\#(Self.wide),"X"],\#(Self.column)]"#
        #expect(try Self.offers(named, above: above, read: read).map(\.badge) == ["Solve for matrix X (3 × 1)"])
        // A side of it is not the whole, and is offered what it was.
        let side = try #require(try Spelt.path(named).first)
        let whole = try Spelt.structure(read)
        #expect(OperationTable.offers(for: side, read: whole) == OperationTable.offers(for: side))
    }

    @Test func aSystemOfMatricesIsSolvedForTheMatrix() throws {
        let rows = #"["eq",["mul",\#(Self.two),"X"],0],["eq",["add","X",\#(Self.two)],\#(Self.two)]"#
        #expect(try Self.offers(#"["system",\#(rows)]"#).map(\.badge) == ["Solve for matrix X (2 × 2)"])
    }

    @Test func aMatrixIsSaidByItsLetterAndItsSize() throws {
        let argument = try Spelt.structure(#"["matrix-of","X",2,3]"#)
        #expect(OperationTable.badge(of: .solve, arguments: [argument]) == "Solve for matrix X (2 × 3)")
        #expect(Said.spoken("Solve for matrix X (2 × 3)") == "Solve for matrix X (2 by 3)")
        let solve = try #require(OperationTable.operations.first { $0.id == .solve })
        #expect(solve.names(taken: [argument]).map(\.text) == ["X"])
    }
}
