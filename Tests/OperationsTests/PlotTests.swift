import ExpressionCore
import Testing

@testable import Operations

/// Plot: which lines have a curve, over which name, and why the others have
/// none.
struct PlotTests {
    /// The name `expression`'s curve is over, or "none" when it is the same
    /// everywhere, or its refusal.
    private func variable(_ expression: String, isTyped: Bool = true) throws -> String {
        let structure = try Spelt.structure(expression)
        do throws(PlotRefusal) {
            return try Plot.height(of: structure, isTyped: isTyped)
                .variable?.text ?? "none"
        } catch {
            return switch error {
            case .notAHeight: "not a height"
            case .noFreeName: "no free name"
            case .freeNames(let names): names.map(\.text).joined(separator: " ")
            case .notWorkedOut, .unchecked: error.sentence
            }
        }
    }

    @Test func anExpressionInOneFreeNameAndAnEquationOfYHaveACurve() throws {
        #expect(try variable(#"["pow","t",2]"#) == "t" && variable(#""x""#) == "x")
        #expect(try variable(#"["eq","y",["pow","x",2]]"#) == "x")
        #expect(try variable(#"["eq","y",3]"#) == "none")
        // k is the sum's own.
        #expect(try variable(#"["sum",["mul","k","x"],"k",1,3]"#) == "x")
        let height = try Plot.height(of: try Spelt.structure(#"["eq","y",["sin","x"]]"#), isTyped: true)
        #expect(height.expression == (try Spelt.structure(#"["sin","x"]"#)))
    }

    @Test func aDefinitionOfAFunctionOfOneNameHasItsCurveOverThatName() throws {
        #expect(try variable(#"["define",["f","t"],["pow","t",2]]"#) == "t")
        // A function of y is over y, and one that is the same everywhere is level.
        #expect(try variable(#"["define",["f","y"],["pow","y",2]]"#) == "y")
        #expect(try variable(#"["define",["f","x"],3]"#) == "x")
        // The curve is over the parameter or none: not over another name.
        #expect(try variable(#"["define",["f","x"],"a"]"#) == "x a")
        #expect(try variable(#"["define",["f","x"],["mul","a","x"]]"#) == "x a")
        for body in [#"["matrix",["x",1],[0,1]]"#, #"["eq","x",1]"#] {
            #expect(try variable(#"["define",["f","x"],\#(body)]"#) == "not a height")
        }
        #expect(try variable(#"["define",["f","x","y"],"x"]"#) == "not a height")
    }

    @Test func whatIsNotAHeightOverOneNameSaysWhy() throws {
        for expression in [
            #"["eq","x",3]"#, #"["eq","y",["add","y",1]]"#, #"["eq",["add",["pow","x",2],["pow","y",2]],4]"#,
            #"["eq",["pow","x",2],"y"]"#, #"["matrix",["x",1],[0,1]]"#, #"["tuple","x",1]"#,
        ] {
            #expect(try variable(expression) == "not a height", "\(expression)")
        }
        #expect(try variable("3") == "no free name" && variable(#"["constant","pi"]"#) == "no free name")
        #expect(try variable(#"["mul","a","x"]"#) == "a x" && variable(#"["eq","y",["mul","a","x"]]"#) == "a x")
        #expect(try variable(#"["eq","y","x"]"#, isTyped: false) == "not a height")
        #expect(
            PlotRefusal.freeNames([Name("a")!, Name("x")!]).sentence
                == "This has 2 names without a value, a, x. Only one can be plotted over.")
    }

    @Test func plotsExampleIsTypedAndHasACurve() throws {
        let plot = OperationTable.plot
        let tree = try ExpressionTree(writing: plot.example, ids: IdentitySource())
        #expect(plot.name == "Plot")
        #expect(try tree.read() == plot.example)
        #expect(try Plot.height(of: plot.example, isTyped: true).variable == Name("x"))
    }
}
