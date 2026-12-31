import ExpressionCore
import Testing

@testable import Operations

/// Plot: which lines have a curve, over which name, and why the others have
/// none.
struct PlotTests {
    /// The name `expression`'s curve is over, or "none" when it is the same
    /// everywhere, or its refusal.
    private func variable(_ expression: String) throws -> String {
        let structure = try Spelt.structure(expression)
        do throws(PlotRefusal) {
            return try Plot.height(of: structure).variable?.text ?? "none"
        } catch {
            return switch error {
            case .notAHeight: "not a height"
            case .noFreeName: "no free name"
            case .withoutValues(let names, let variable): "\(variable.text) needs \(names.map(\.text).joined())"
            default: error.sentence
            }
        }
    }

    @Test func anExpressionInOneFreeNameAndAnEquationOfYHaveACurve() throws {
        #expect(try variable(#"["pow","t",2]"#) == "t" && variable(#""x""#) == "x")
        #expect(try variable(#"["eq","y",["pow","x",2]]"#) == "x")
        #expect(try variable(#"["eq","y",3]"#) == "none")
        // k is the sum's own.
        #expect(try variable(#"["sum",["mul","k","x"],"k",1,3]"#) == "x")
        let height = try Plot.height(of: try Spelt.structure(#"["eq","y",["sin","x"]]"#))
        #expect(height.expression == (try Spelt.structure(#"["sin","x"]"#)))
    }

    @Test func aDefinitionOfAFunctionOfOneNameHasItsCurveOverThatName() throws {
        #expect(try variable(#"["define",["f","t"],["pow","t",2]]"#) == "t")
        // A function of y is over y, and one that is the same everywhere is level.
        #expect(try variable(#"["define",["f","y"],["pow","y",2]]"#) == "y")
        #expect(try variable(#"["define",["f","x"],3]"#) == "x")
        // The curve is over the parameter or none: not over another name.
        #expect(try variable(#"["define",["f","x"],"a"]"#) == "x needs a")
        #expect(try variable(#"["define",["f","x"],["mul","a","x"]]"#) == "x needs a")
        for body in [#"["matrix",["x",1],[0,1]]"#, #"["eq","x",1]"#] {
            #expect(try variable(#"["define",["f","x"],\#(body)]"#) == "not a height")
        }
        #expect(try variable(#"["define",["f","x","y"],"x"]"#) == "not a height")
    }

    @Test func whatIsNotAHeightOverOneNameSaysWhy() throws {
        for expression in [
            #"["eq","x",3]"#, #"["eq","y",["add","y",1]]"#, #"["eq",["add",["pow","x",2],["pow","y",2]],4]"#,
            #"["eq",["pow","x",2],"y"]"#, #"["lt","y",["pow","x",2]]"#, #"["gt","y",["pow","x",2]]"#,
            #"["le","y",["pow","x",2]]"#, #"["ge","y",["pow","x",2]]"#, #"["matrix",["x",1],[0,1]]"#,
            #"["tuple","x",1]"#,
        ] {
            #expect(try variable(expression) == "not a height", "\(expression)")
        }
        #expect(try variable("3") == "no free name" && variable(#"["constant","pi"]"#) == "no free name")
    }

    @Test func aCurveOfSeveralNamesIsOverXThenTThenThetaThenTheLastOfThem() throws {
        for (expression, over) in [
            (#"["mul","a","x"]"#, "x needs a"), (#"["mul","x","t","θ"]"#, "x needs tθ"),
            (#"["mul","θ","z","t"]"#, "t needs θz"), (#"["mul","z","θ","a"]"#, "θ needs za"),
            (#"["mul","b","c","a"]"#, "c needs ba"), (#"["eq","y",["mul","a","x"]]"#, "x needs a"),
            // The parameter, whatever else is there.
            (#"["define",["f","a"],["mul","a","x"]]"#, "a needs x"),
        ] {
            #expect(try variable(expression) == over, "\(expression)")
        }
    }

    @Test func anEquationInXAndYWithNoHeightHasTheDifferenceOfItsSides() throws {
        for (left, right) in [
            (#"["add",["pow","x",2],["pow","y",2]]"#, "4"), (#"["pow","x",2]"#, #""y""#), (#""x""#, "3"),
            (#"["pow","y",2]"#, "4"), (#""y""#, #"["mul","x","y"]"#),
        ] {
            let found = try Plot.plane(of: try Spelt.structure(#"["eq",\#(left),\#(right)]"#))
            #expect(found?.expression == (try Spelt.structure(#"["add",\#(left),["mul",-1,\#(right)]]"#)), "\(left)")
            #expect(found?.comparison == nil)
        }
        // Each of these has a curve by height, or would with a value for a.
        for line in [
            #"["eq","y",["pow","x",2]]"#, #""x""#, #"["define",["f","t"],["pow","t",2]]"#,
            #"["eq","y",["mul","a","x"]]"#, #"["mul","a","x"]"#, "3",
        ] {
            #expect(try Plot.plane(of: try Spelt.structure(line)) == nil, "\(line)")
        }
        for line in [
            #"["eq","t",3]"#, #"["eq",1,2]"#, #"["lt",1,2]"#, #"["ge","t",3]"#, #"["tuple","x","y"]"#,
            #"["eq","x",["matrix",["x",1],[0,1]]]"#, #"["le",["lt",0,"x"],"y"]"#, #"["gt",["ge","y","x"],0]"#,
            #"["system",["eq","y","x"],["eq","y",["pow","x",2]]]"#,
        ] {
            #expect(throws: PlotRefusal.notAHeight, "\(line)") { try Plot.plane(of: try Spelt.structure(line)) }
        }
        for head in ["eq", "lt", "ge"] {
            #expect(throws: PlotRefusal.withoutValues([Name("r")!], over: Name("x")!)) {
                try Plot.plane(of: try Spelt.structure(#"["\#(head)",["mul","x","y"],"r"]"#))
            }
        }
    }

    /// It is below 0 where the inequality holds, whichever way it is written.
    @Test func anInequalityHasTheDifferenceThatIsBelowZeroWhereItHolds() throws {
        let line = #"["add","x",1]"#
        for (head, comparison, isLeftFirst) in [
            ("lt", Comparison.less, true), ("le", .lessOrEqual, true), ("gt", .greater, false),
            ("ge", .greaterOrEqual, false),
        ] {
            let found = try Plot.plane(of: try Spelt.structure(#"["\#(head)","y",\#(line)]"#))
            let sides = isLeftFirst ? #""y",["mul",-1,\#(line)]"# : #"\#(line),["mul",-1,"y"]"#
            #expect(found?.expression == (try Spelt.structure(#"["add",\#(sides)]"#)), "\(head)")
            #expect(found?.comparison == comparison)
        }
    }

    @Test func anAnswersCurveIsOverANameOfItsQuestion() throws {
        let (nameA, nameX) = (Name("a")!, Name("x")!)
        func over(_ answer: String, _ names: [Name]) throws -> Name? {
            try Plot.height(ofAnswer: try Spelt.structure(answer), toQuestionIn: names).variable
        }
        #expect(try over(#"["mul",2,"x"]"#, [nameX]) == nameX && over("3", [nameX]) == nameX)
        #expect(throws: PlotRefusal.withoutValues([nameA], over: nameX)) { try over(#""a""#, [nameA, nameX]) }
        for names in [[], [nameA, nameX]] { #expect(throws: PlotRefusal.noFreeName) { try over("3", names) } }
        let level = try Plot.height(ofAnswer: try Spelt.structure("3"), toQuestionIn: [nameA, nameX], by: nameA)
        #expect(level.variable == nameA)
        #expect(throws: PlotRefusal.notAHeight) { try over(#"["eq","y","x"]"#, [nameX]) }
    }

    @Test func eachRefusalAboutANameSaysWhichNameAndWhy() {
        let (nameA, nameB) = (Name("a")!, Name("b")!)
        let refusals: [PlotRefusal] = [
            .withoutValues([nameA], over: Name("x")!), .withoutValues([nameA, nameB], over: Name("x")!),
            .isAnAxis(nameA), .definedBelow(nameA), .neededByAnother(nameA), .isAVariable(nameA), .noRoom(nameA),
            .answersAnother(nameA),
        ]
        #expect(Set(refusals.map(\.sentence)).count == refusals.count)
        for refusal in refusals { #expect(refusal.sentence.hasPrefix("a") && refusal.sentence.hasSuffix(".")) }
        #expect(refusals[1].sentence == "a, b have no value here. Plot this again to give each one.")
    }

    @Test func plotsExampleIsTypedAndHasACurve() throws {
        let plot = OperationTable.plot
        let tree = try ExpressionTree(writing: plot.example, ids: IdentitySource())
        #expect(plot.name == "Plot")
        #expect(try tree.read() == plot.example)
        #expect(try Plot.height(of: plot.example).variable == Name("x"))
    }
}
