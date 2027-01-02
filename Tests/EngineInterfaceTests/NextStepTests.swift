import EngineInterface
import ExpressionCore
import Operations
import Testing

/// What a request with no result says can be done next, where there is
/// something, and that nothing more is claimed than was found.
struct NextStepTests {
    private static func said(
        _ expression: String, _ sentence: Sentence, _ operation: OperationID = .simplify, _ arguments: [String] = []
    ) throws -> String {
        EngineRequest(
            operation: operation, expression: try spelt(expression), arguments: try arguments.map(spelt)
        ).sentence(after: sentence)
    }

    private static func spelt(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static let sine = #"["sin",["sin","x"]]"#

    @Test func anEquationNotSolvedIsNotSaidToHaveNoSolution() throws {
        let none = "No way to solve this was found."
        for (equation, next) in [
            (#"["eq",["sin","x"],["pow","x",3]]"#, " Plotting each side may show where they meet."),
            (#"["eq",["sin","x"],["mul","a","x"]]"#, " Numbers in place of its other letters may help."),
            (#"["eq",["sin","x"],["mul",["constant","i"],"x"]]"#, ""),
        ] {
            #expect(try Self.said(equation, .cannotSolve, .solve, [#""x""#]) == none + next, "\(equation)")
        }
        // The one name in it is not the one it is solved for.
        #expect(try Self.said(#"["eq",["sin","x"],2]"#, .cannotSolve, .solve, [#""y""#]) == none)
        #expect(try Self.said(#"["eq",["sin","x"],2]"#, .noSolution, .solve, [#""x""#]) == "There is no solution.")
    }

    /// Numbers for the other letters would not make a system linear, nor would a plot show it.
    @Test func ofASystemNotSolvedNothingIsNamedToTry() throws {
        let system = #"["system",["eq","y",["pow","x",2]],["eq","y","k"]]"#
        for argument in [#"["list","x","y"]"#, #""x""#] {
            #expect(try Self.said(system, .cannotSolve, .solve, [argument]) == "No way to solve this was found.")
        }
        let equation = #"["eq",["mul","x","y"],"k"]"#
        let together = #"["list","x","y"]"#
        #expect(try Self.said(equation, .cannotSolve, .solve, [together]) == "No way to solve this was found.")
    }

    @Test func aDecimalIsNamedOnlyWhereOneIsWorkedOut() throws {
        let decimal = "No exact value was found. Try it as a decimal."
        let ends = #"["integral",\#(Self.sine),"x",0,1]"#
        for sentence in [Sentence.noAntiderivative, .couldNotDoThis] {
            #expect(try Self.said(ends, sentence) == decimal)
            #expect(try Self.said(ends, sentence, .factor) == decimal)
            #expect(try Self.said(ends, sentence, .approximate, ["10"]) == "No decimal was found.")
        }
        #expect(try Self.said(#"["limit",["div","x",["gamma","x"]],"x",1]"#, .couldNotDoThis) == decimal)
        let sum = #"["sum",["div",1,["pow","k",3]],"k",1,["constant","infinity"]]"#
        #expect(try Self.said(sum, .couldNotDoThis) == decimal)
        #expect(try Self.said(#"["sum",["sin","k"],"k",1,1000]"#, .tooLarge) == decimal)
        let large = "This is too large to work out."
        #expect(try Self.said(#"["pow",10,["pow",10,10]]"#, .tooLarge) == large)
        #expect(try Self.said(sum, .tooLarge, .approximate, ["10"]) == large)
        let (undone, none) = ("This could not be worked out.", "No antiderivative was found.")
        #expect(try Self.said(#"["derivative",["abs","x"],"x"]"#, .couldNotDoThis) == undone)
        #expect(try Self.said(#"["add",\#(sum),["derivative","x","x"]]"#, .couldNotDoThis) == undone)
        #expect(try Self.said(#"["mul",\#(sum),["matrix",[1,2]]]"#, .couldNotDoThis) == undone)
        #expect(
            try Self.said(#"["sum",["div",1,["pow","k",3]],"k",1,"n"]"#, .couldNotDoThis)
                == undone + " With numbers for its letters it may have a decimal.")
        #expect(
            try Self.said(#"["integral",\#(Self.sine),"x",0,"b"]"#, .noAntiderivative)
                == none + " With numbers for its letters it may have a decimal.")
        let between = none + " Between two numbers it may have a decimal."
        #expect(try Self.said(#"["integral",\#(Self.sine),"x"]"#, .noAntiderivative) == between)
        #expect(try Self.said(Self.sine, .noAntiderivative, .integrate, [#""x""#]) == between)
        #expect(try Self.said(#"["sin",["mul","a",\#(Self.sine)]]"#, .noAntiderivative, .integrate, [#""x""#]) == none)
    }

    @Test func aLimitFromBothSidesSaysThatOneSideMayHaveOne() throws {
        let none = "The limit does not exist."
        let overX = #"["div",1,"x"]"#
        #expect(
            try Self.said(#"["limit",\#(overX),"x",0]"#, .limitDoesNotExist)
                == none + " One from the left or the right may.")
        #expect(try Self.said(#"["limit",["sin","x"],"x",["constant","infinity"]]"#, .limitDoesNotExist) == none)
        #expect(try Self.said(#"["limit-right",["sin",\#(overX)],"x",0]"#, .limitDoesNotExist) == none)
    }

    @Test func whatAnOperationIsNotGivenIsWhatItTakes() throws {
        #expect(try Self.said(#""x""#, .argumentsDoNotFit, .solve) == "Only an equation can be solved.")
        for operation in [OperationID.determinant, .inverse, .transpose, .eigenvalues, .rowReduce] {
            #expect(try Self.said(#""x""#, .argumentsDoNotFit, operation) == "This needs a matrix.")
        }
        #expect(try Self.said(#""x""#, .argumentsDoNotFit, .expand) == "This cannot be done to what is on this line.")
    }

    /// The rest say the same whatever was asked.
    @Test func everyOtherSentenceIsAsItIsInTheTable() throws {
        let toldApart: Set<Sentence> = [
            .argumentsDoNotFit, .cannotSolve, .noAntiderivative, .limitDoesNotExist,
        ]
        for sentence in Sentence.allCases where !toldApart.contains(sentence) {
            #expect(try Self.said(#""x""#, sentence) == sentence.text)
        }
    }
}
