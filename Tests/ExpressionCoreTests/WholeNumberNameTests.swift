import Testing

@testable import ExpressionCore

/// Any whole number, the k of a family of solutions, is a constant and no
/// name, and is shown by the first letter the worksheet does not use.
struct WholeNumberNameTests {
    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(expression))
    }

    private static func names(_ letters: String) -> Set<Name> {
        Set(letters.compactMap { Name(String($0)) })
    }

    @Test func theLetterIsTheFirstOfKNMJAndThenTheAlphabetThatIsNotUsed() {
        #expect(Name.wholeNumber(avoiding: []).text == "k")
        #expect(Name.wholeNumber(avoiding: Self.names("k")).text == "n")
        #expect(Name.wholeNumber(avoiding: Self.names("xkn")).text == "m")
        #expect(Name.wholeNumber(avoiding: Self.names("knm")).text == "j")
        #expect(Name.wholeNumber(avoiding: Self.names("knmja")).text == "b")
        #expect(Name.wholeNumber(avoiding: Self.names("n")).text == "k")
        // Every candidate is one letter, and none is given twice.
        #expect(Name.wholeNumberCandidates.count == 26 && Set(Name.wholeNumberCandidates).count == 26)
        #expect(Name.wholeNumber(avoiding: Set(Name.wholeNumberCandidates)).text == "k")
    }

    @Test func aFamilyIsShownWithTheLetterInPlaceOfTheConstantAndHoldsNoNameOfItsOwn() throws {
        let family = try Self.structure(
            #"["eq","x",["add",["div",["constant","pi"],6],["mul",2,["constant","whole-number"],["constant","pi"]]]]"#)
        let (letterN, letterJ) = (try #require(Name("n")), try #require(Name("j")))
        #expect(family.holdsWholeNumber)
        #expect(family.names == Self.names("x"))
        let shown = family.naming(wholeNumber: letterN)
        let named = try Self.structure(
            #"["eq","x",["add",["div",["constant","pi"],6],["mul",2,"n",["constant","pi"]]]]"#)
        #expect(shown == named)
        #expect(!shown.holdsWholeNumber)
        let plain = try Self.structure(#"["eq","k",["mul","k",["constant","pi"]]]"#)
        #expect(!plain.holdsWholeNumber && plain.naming(wholeNumber: letterN) == plain)
        let matrix = try Self.structure(#"["matrix",[["sin",["constant","whole-number"]],1]]"#)
        #expect(matrix.holdsWholeNumber)
        let inJ = try Self.structure(#"["matrix",[["sin","j"],1]]"#)
        #expect(matrix.naming(wholeNumber: letterJ) == inJ)
    }

    @Test func theNamesOfAStructureAndOfATreeAreEveryNameAFunctionsAndABoundOneAmongThem() throws {
        let structure = try Self.structure(#"["add",["sum",["f","k"],"k",1,"n"],["matrix",["a",["constant","e"]]]]"#)
        #expect(structure.names == Self.names("fkna"))
        let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
        #expect(tree.names == Self.names("fkna"))
    }

    @Test func theConstantIsSpokenAndDrawnAsNoNameWhereNoLetterIsGiven() throws {
        let family = try Self.structure(#"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#)
        let tree = try ExpressionTree(writing: family, ids: IdentitySource())
        #expect(try tree.read() == family)
        #expect(tree.spokenForm() == "x equals the whole number k pi")
        let letter = try #require(Name("k"))
        let named = try ExpressionTree(writing: family.naming(wholeNumber: letter), ids: IdentitySource())
        #expect(named.spokenForm() == "x equals k pi")
    }
}
