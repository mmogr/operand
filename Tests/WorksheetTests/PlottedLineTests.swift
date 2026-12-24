import EngineInterface
import ExpressionCore
import Testing

@testable import Operations
@testable import Worksheet

/// A plotted line's curve is worked out from the line each time, with the
/// values its names have, so it is never one of a line or a value past.
@Suite(.timeLimit(.minutes(1)))
struct PlottedLineTests {
    static func height(_ expression: String, over variable: String? = "x") throws -> LineCurve {
        .height(CurveHeight(expression: try Typed.structure(expression), variable: variable.flatMap { Name($0) }))
    }

    /// The one line of a worksheet, and whether it is offered Plot.
    static func only(_ worksheet: Worksheet) throws -> (line: Line, isOffered: Bool) {
        let line = try #require(worksheet.lines.first)
        return (line, worksheet.isOfferedPlot(line.id))
    }

    @Test func aLinesCurveIsOfWhatItSaysWithItsNamesGivenTheirValues() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","a",["add",1,1]]"#, #"["mul","a","x"]"#, #"["eq","y",["mul","a","x"]]"#,
            #"["mul","b","x"]"#, #"["define","c",["pow","x",2]]"#, #"["eq","y","a"]"#, #""a""#)
        let lines = worksheet.lines
        #expect(lines[1].curve == (try Self.height(#"["mul",2,"x"]"#)))
        #expect(lines[2].curve == (try Self.height(#"["mul",2,"x"]"#)))
        #expect(
            lines[3].curve == .none(.withoutValues([try VariableTests.name("b")], over: try VariableTests.name("x"))))
        #expect(lines[4].curve == (try Self.height(#"["pow","x",2]"#)))
        #expect(lines[5].curve == (try Self.height("2", over: nil)))
        #expect(lines[6].curve == .none(.noFreeName))
        #expect(worksheet.offered == [false, true, true, true, true, true, false])
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.applying(.plotLine(lines[6].id)) }
    }

    @Test func aPlottedLineKeepsItsNumberAsItIsEditedAndSaysWhyItHasNoCurve() async throws {
        let typed = try await Worksheet().typing(#""x""#, #""t""#, #"["pow","x",2]"#)
        let ids = typed.lines.map(\.id)
        var worksheet = try ids.reduce(typed) { try $0.applying(.plotLine($1)) }
        #expect(worksheet.lines.map(\.plot) == [0, 1, 2] && !worksheet.isOfferedPlot(ids[0]))
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.applying(.plotLine(ids[0])) }
        worksheet = try worksheet.applying(.editLine(ids[1], try Typed.unfinished()))
        // The line says itself that it does not read.
        #expect(worksheet.lines[1].plot == 1 && worksheet.lines[1].curve == .none(nil))
        #expect(worksheet.plotSentence(of: ids[1]) == nil && worksheet.lines[1].state.sentence != nil)
        worksheet = try worksheet.applying(.editLine(ids[1], try Typed.tree(#"["eq","t",3]"#)))
        #expect(worksheet.plotSentence(of: ids[1]) == PlotRefusal.notAHeight.sentence)
        #expect(worksheet.plotSentence(of: ids[0]) == nil)
        // The number of one taken away, or deleted, goes to the next.
        worksheet = try worksheet.applying(.unplotLine(ids[0])).applying(.removeLine(ids[1]))
        #expect(worksheet.lines.map(\.plot) == [nil, 2])
        #expect(try worksheet.applying(.plotLine(ids[0])).lines.map(\.plot) == [0, 2])
    }

    @Test func aPlottedLineWaitsForTheValuesItUses() async throws {
        let typed = try await Worksheet().typing(#"["define","a",["sqrt",2]]"#, #"["mul","a","x"]"#, #""x""#)
        #expect(typed.lines[1].curve == .waiting && !typed.offered[1])
        let request = try WorksheetModelTests.simplify(#"["sqrt",2]"#)
        let failed = typed.answering(typed.lines[0].id, request, with: .failed(.noSolution))
        #expect(failed.lines[1].curve == .none(nil))
        let answer = Answer.result(EngineResult(.init(request.expression), check: .unchecked))
        let answered = typed.answering(typed.lines[0].id, request, with: answer)
        #expect(answered.lines[1].curve == (try Self.height(#"["mul",["sqrt",2],"x"]"#)))
    }

    /// The engine answers no line typed so, and none that one uses would say
    /// that it is.
    @Test func aNameWithAnApproximateAnswerCannotBeUsedAndItsOwnCurveIsApproximate() async throws {
        let request = try WorksheetModelTests.simplify(#"["sqrt",2]"#)
        let name = try VariableTests.name("a")
        for isApproximate in [true, false] {
            let typed = try await Worksheet().typing(
                #"["define","a",["sqrt",2]]"#, #"["define","b","a"]"#, #"["define",["f","x"],["mul","a","x"]]"#,
                #"["mul","a","x"]"#, #"["f","x"]"#, #""x""#)
            let form = EngineResult.Form(try Typed.structure(#"["decimal",141,2]"#), isApproximate: isApproximate)
            let answered = await typed.answering(
                typed.lines[0].id, request, with: .result(EngineResult(form, check: .numeric))
            ).settled
            #expect(answered.lines.map(\.isCurveApproximate) == [isApproximate, false, false, false, false, false])
            guard isApproximate else {
                #expect(answered.lines[3].curve == (try Self.height(#"["mul",["decimal",141,2],"x"]"#)))
                continue
            }
            for line in answered.lines[1...3] { #expect(line.state == .refused(.holdsRounded(name))) }
            #expect(answered.lines[3].curve == .none(nil))
            #expect(answered.lines[4].state == .refused(.definitionRefused(try VariableTests.name("f"))))
            #expect(answered.lines[0].state.forms.first?.isApproximate == true)
        }
    }

    @Test func aPlottedLineHasNoCurveWhileANameItUsesHasADefinitionThatDoesNotRead() async throws {
        let typed = try await Worksheet().keying("a:4", "a*x")
        let (definition, line) = (typed.lines[0].id, typed.lines[1].id)
        let plotted = try typed.applying(.plotLine(line))
        let unread = try await plotted.changing(.editLine(definition, try Keyed.tree("a:3+")))
        #expect(unread.lines[1].plot == 0 && unread.lines[1].curve == .none(nil))
        // The line says why itself, so its mark does not say it again.
        #expect(unread.plotSentence(of: line) == nil)
        #expect(unread.lines[1].state == .refused(.definitionRefused(try VariableTests.name("a"))))
        let read = try await unread.changing(.editLine(definition, try Keyed.tree("a:4")))
        #expect(read.lines[1].curve == plotted.lines[1].curve && plotted.lines[1].curve != .none(nil))
    }

    @Test func aFunctionOfOneNameAndACallHaveTheCurveOfWhatTheFunctionSays() async throws {
        let worksheet = try await Worksheet().keying(
            "a:2", "f(x):ax^2", "f(x)", "f(t+1)", "f(3)", "g(x,y):x-y", "g(x,1)", "g(x,z)", "y=f(x)")
        let lines = worksheet.lines
        #expect(lines[2].curve == (try Self.height(#"["mul",2,["pow","x",2]]"#)))
        #expect(lines[3].curve == (try Self.height(#"["mul",2,["pow",["add","t",1],2]]"#, over: "t")))
        #expect(lines[4].curve == .none(.noFreeName))
        #expect(lines[6].curve == (try Self.height(#"["add","x",["mul",-1,1]]"#)))
        #expect(
            lines[7].curve == .none(.withoutValues([try VariableTests.name("z")], over: try VariableTests.name("x"))))
        #expect(lines[8].curve == lines[2].curve)
        #expect(lines[1].curve == lines[2].curve && lines[5].curve == .none(.notAHeight))
        let offered = [false, true, true, true, false, false, true, true, true]
        #expect(worksheet.offered == offered)
    }

    @Test func aPlottedFunctionAndACallFollowItAndOneLeftWithNoCurveSaysWhy() async throws {
        let typed = try await Worksheet().keying("f(x):x^2", "f(x)", "x")
        let plotted = try typed.lines.reduce(typed) { try $0.applying(.plotLine($1.id)) }
        let changed = try plotted.applying(.editLine(typed.lines[0].id, try Keyed.tree("f(x):x+1")))
        for line in changed.lines.prefix(2) { #expect(line.curve == (try Self.height(#"["add","x",1]"#))) }
        // With no function above, the line says itself that it does not read.
        let removed = try plotted.applying(.removeLine(typed.lines[0].id))
        #expect(removed.lines[0].curve == .none(nil) && removed.lines[0].state.sentence != nil)
        for (keys, refusal) in [("g(x,y):x+1", PlotRefusal.notAHeight), ("g(x):∂x>f(x)>", .notWorkedOut)] {
            let defined = try plotted.applying(.editLine(typed.lines[2].id, try Keyed.tree(keys)))
            #expect(defined.plotSentence(of: defined.lines[2].id) == refusal.sentence, "\(keys)")
        }
    }

    /// What each has as its answer. The engine checks an indefinite integral
    /// alone.
    static let unchecked = [
        #"["derivative",["pow","x",2],"x"]"#: #"["mul",2,"x"]"#,
        #"["add",["derivative",["pow","x",2],"x"],1]"#: #"["add",["mul",2,"x"],1]"#,
        #"["integral",["mul","x","y"],"y",0,1]"#: #"["div","x",2]"#,
        #"["sum",["mul","k","x"],"k",1,3]"#: #"["mul",6,"x"]"#,
        #"["product",["add","k","x"],"k",1,2]"#: #"["mul",["add","x",1],["add","x",2]]"#,
        #"["limit",["div",["sin",["mul","x","h"]],"h"],"h",0]"#: #""x""#,
    ]
    static let checked = [
        #"["integral","x","x"]"#: #"["div",["pow","x",2],2]"#,
        #"["mul",2,["integral","x","x"]]"#: #"["pow","x",2]"#,
    ]

    /// The line typed as `expression`, once answered as `result`.
    private func answered(
        _ expression: String, _ result: String, _ check: EngineResult.Check
    ) async throws -> (
        line: Line, isOffered: Bool
    ) {
        let typed = try await Worksheet().typing(expression)
        #expect(typed.lines[0].curve == .waiting && !typed.offered[0], "\(expression)")
        let answer = Answer.result(EngineResult(.init(try Typed.structure(result)), check: check))
        return try Self.only(
            typed.answering(typed.lines[0].id, try WorksheetModelTests.simplify(expression), with: answer))
    }

    @Test func aLineThatHoldsATemplateTheEngineWorksOutHasTheCurveOfItsAnswer() async throws {
        for (expression, result) in Self.unchecked {
            let (line, isOffered) = try await answered(expression, result, .unchecked)
            #expect(line.curve == (try Self.height(result)) && isOffered, "\(expression)")
        }
        for (expression, result) in Self.checked {
            for check in [EngineResult.Check.symbolic, .numeric] {
                let (line, isOffered) = try await answered(expression, result, check)
                #expect(line.curve == (try Self.height(result)) && isOffered, "\(expression)")
            }
            let (line, isOffered) = try await answered(expression, result, .unchecked)
            #expect(line.curve == .none(.unchecked) && !isOffered, "\(expression)")
        }
    }

    @Test func aLineThatHoldsATemplateAndHasNoAnswerInOneNameIsNotOfferedPlot() async throws {
        let derivative = #"["derivative",["mul","a",["pow","x",2]],"x"]"#
        let square = #"["derivative",["pow","x",2],"x"]"#
        let typed = try await Worksheet().typing(
            derivative, #"["eq","y",\#(square)]"#, #"["eq",\#(square),2]"#)
        #expect(typed.lines[1].curve == .none(.notWorkedOut) && !typed.offered[1])
        #expect(typed.lines[2].curve == .none(.holdsAPartNotWorkedOut) && !typed.offered[2])
        let request = try WorksheetModelTests.simplify(derivative)
        let needsValue = LineCurve.none(
            .withoutValues([try VariableTests.name("a")], over: try VariableTests.name("x")))
        // The question is in a and x, so an answer in a is not over a, and
        // one in neither is level over x, which it differentiates by.
        let answers: [(LineCurve, Answer)] = [
            (.none(nil), .failed(.couldNotDoThis)), (needsValue, try Self.result(#"["mul",2,"a","x"]"#)),
            (needsValue, try Self.result(#""a""#)), (try Self.height("3"), try Self.result("3")),
        ]
        for (curve, answer) in answers {
            let answered = typed.answering(typed.lines[0].id, request, with: answer)
            #expect(answered.lines[0].curve == curve && answered.offered[0] == (curve != .none(nil)), "\(answer)")
        }
        #expect(typed.stopping(typed.lines[0].id, request).lines[0].curve == .none(nil))
    }

    private static func result(_ expression: String) throws -> Answer {
        .result(EngineResult(.init(try Typed.structure(expression)), check: .unchecked))
    }

    @Test func anAnswerThatHasLostTheOneNameOfItsQuestionIsALevelLineOverIt() async throws {
        for (expression, result) in [
            (#"["derivative",["mul",3,"x"],"x"]"#, "3"), (#"["derivative","x","x"]"#, "1"),
            (#"["limit",["div",["add","h","t"],["add","h","t"]],"h",0]"#, "1"),
        ] {
            let (line, isOffered) = try await answered(expression, result, .unchecked)
            #expect(line.curve == (try Self.height(result, over: expression.contains("t\"]") ? "t" : "x")) && isOffered)
        }
        // This asks about no name, so its answer is one number.
        let (line, isOffered) = try await answered(#"["integral","x","x",0,1]"#, #"["div",1,2]"#, .unchecked)
        #expect(line.curve == .none(.noFreeName) && !isOffered)
    }

    /// x is not a name of what is asked once something is in its place.
    @Test func aLineThatPutsSomethingInPlaceOfANameIsOverWhatIsPutThere() async throws {
        let typed = try await Worksheet().typing(#"["mul","a","x"]"#)
        for (replacement, result, curve) in [
            ("2", #"["mul",2,"a"]"#, try Self.height(#"["mul",2,"a"]"#, over: "a")),
            (#""t""#, #"["mul","a","t"]"#, .none(.withoutValues([Name("a")!], over: Name("t")!))),
        ] {
            let origin = Origin(
                operation: .substitute, arguments: [.name(Name("x")!), try Typed.structure(replacement)],
                source: typed.lines[0].id)
            let made = try typed.applying(
                .insertLine(typed.lines[0].expression, origin: origin, section: typed.sections[0].id, index: 1))
            let request = try #require(made.asking.first { $0.line == made.lines[1].id }?.request)
            let answered = made.answering(made.lines[1].id, request, with: try Self.result(result))
            #expect(answered.lines[1].curve == curve, "\(replacement)")
        }
        let one = try await Worksheet().typing(#"["mul",3,"x"]"#)
        let origin = Origin(
            operation: .substitute, arguments: [.name(Name("x")!), try Typed.structure("2")], source: one.lines[0].id)
        let made = try one.applying(
            .insertLine(one.lines[0].expression, origin: origin, section: one.sections[0].id, index: 1))
        let request = try #require(made.asking.first { $0.line == made.lines[1].id }?.request)
        let answered = made.answering(made.lines[1].id, request, with: try Self.result("6"))
        #expect(answered.lines[1].curve == .none(.noFreeName) && !answered.offered[1])
    }

    @Test func aLineABadgeMadeHasTheCurveOfItsResultIfThatIsAnExpression() async throws {
        let square = try Typed.structure(#"["pow","x",2]"#)
        let typed = try await Worksheet().typing(#"["pow","x",2]"#)
        for (result, curve) in [
            (#"["mul",2,"x"]"#, try Self.height(#"["mul",2,"x"]"#)), ("2", try Self.height("2")),
            (#"["eq","y","x"]"#, .none(.notAHeight)), (#"["list","x",1]"#, .none(.notAHeight)),
            (#"["matrix",["x"]]"#, .none(.notAHeight)),
        ] {
            let origin = Origin(
                operation: .differentiate, arguments: [.name(try VariableTests.name("x"))], source: typed.lines[0].id)
            let made = try typed.applying(
                .insertLine(typed.lines[0].expression, origin: origin, section: typed.sections[0].id, index: 1))
            #expect(made.lines[1].curve == .waiting)
            let request = EngineRequest(operation: .differentiate, expression: square, arguments: origin.arguments)
            let answer = Answer.result(EngineResult(.init(try Typed.structure(result)), check: .unchecked))
            #expect(made.answering(made.lines[1].id, request, with: answer).lines[1].curve == curve, "\(result)")
        }
    }
}

extension Worksheet {
    /// Whether each line is offered Plot, in order.
    var offered: [Bool] { lines.map { isOfferedPlot($0.id) } }
}
