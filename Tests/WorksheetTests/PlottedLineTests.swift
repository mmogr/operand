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

    @Test func aLinesCurveIsOfWhatItSaysWithItsNamesGivenTheirValues() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","a",["add",1,1]]"#, #"["mul","a","x"]"#, #"["eq","y",["mul","a","x"]]"#,
            #"["mul","b","x"]"#, #"["define","c",["pow","x",2]]"#, #"["eq","y","a"]"#, #""a""#)
        let lines = worksheet.lines
        #expect(lines[1].curve == (try Self.height(#"["mul",2,"x"]"#)))
        #expect(lines[2].curve == (try Self.height(#"["mul",2,"x"]"#)))
        #expect(lines[3].curve == .none(.freeNames([try VariableTests.name("b"), try VariableTests.name("x")])))
        #expect(lines[4].curve == (try Self.height(#"["pow","x",2]"#)))
        #expect(lines[5].curve == (try Self.height("2", over: nil)))
        #expect(lines[6].curve == .none(.noFreeName))
        #expect(lines.map(\.isOfferedPlot) == [false, true, true, false, true, true, false])
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.applying(.plotLine(lines[3].id)) }
    }

    @Test func aPlottedLineKeepsItsNumberAsItIsEditedAndSaysWhyItHasNoCurve() async throws {
        let typed = try await Worksheet().typing(#""x""#, #""t""#, #"["pow","x",2]"#)
        let ids = typed.lines.map(\.id)
        var worksheet = try ids.reduce(typed) { try $0.applying(.plotLine($1)) }
        #expect(worksheet.lines.map(\.plot) == [0, 1, 2] && !worksheet.lines[0].isOfferedPlot)
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.applying(.plotLine(ids[0])) }
        worksheet = try worksheet.applying(.editLine(ids[1], try Typed.unfinished()))
        // The line says itself that it does not read.
        #expect(worksheet.lines[1].plot == 1 && worksheet.lines[1].curve == .none(nil))
        #expect(worksheet.lines[1].plotSentence == nil && worksheet.lines[1].state.sentence != nil)
        worksheet = try worksheet.applying(.editLine(ids[1], try Typed.tree(#"["eq","x",3]"#)))
        #expect(worksheet.lines[1].plotSentence == PlotRefusal.notAHeight.sentence)
        #expect(worksheet.lines[0].plotSentence == nil)
        // The number of one taken away, or deleted, goes to the next.
        worksheet = try worksheet.applying(.unplotLine(ids[0])).applying(.removeLine(ids[1]))
        #expect(worksheet.lines.map(\.plot) == [nil, 2])
        #expect(try worksheet.applying(.plotLine(ids[0])).lines.map(\.plot) == [0, 2])
    }

    @Test func aPlottedLineWaitsForTheValuesItUses() async throws {
        let typed = try await Worksheet().typing(#"["define","a",["sqrt",2]]"#, #"["mul","a","x"]"#, #""x""#)
        #expect(typed.lines[1].curve == .waiting && !typed.lines[1].isOfferedPlot)
        let request = try WorksheetModelTests.simplify(#"["sqrt",2]"#)
        let failed = typed.answering(typed.lines[0].id, request, with: .failed(.noSolution))
        #expect(failed.lines[1].curve == .none(nil))
        let answer = Answer.result(EngineResult(.init(request.expression), check: .unchecked))
        let answered = typed.answering(typed.lines[0].id, request, with: answer)
        #expect(answered.lines[1].curve == (try Self.height(#"["mul",["sqrt",2],"x"]"#)))
    }

    @Test func aPlottedLineHasNoCurveWhileANameItUsesHasADefinitionThatDoesNotRead() async throws {
        let typed = try await Worksheet().keying("a:4", "a*x")
        let (definition, line) = (typed.lines[0].id, typed.lines[1].id)
        let plotted = try typed.applying(.plotLine(line))
        let unread = try await plotted.changing(.editLine(definition, try Keyed.tree("a:3+")))
        #expect(unread.lines[1].plot == 0 && unread.lines[1].curve == .none(nil))
        // The line says why itself, so its mark does not say it again.
        #expect(unread.lines[1].plotSentence == nil)
        #expect(unread.lines[1].state == .refused(.definitionRefused(try VariableTests.name("a"))))
        let read = try await unread.changing(.editLine(definition, try Keyed.tree("a:4")))
        #expect(read.lines[1].curve == plotted.lines[1].curve && plotted.lines[1].curve != .none(nil))
    }

    @Test func aFunctionOfOneNameAndACallHaveTheCurveOfWhatTheFunctionSays() async throws {
        let lines = try await Worksheet().keying(
            "a:2", "f(x):ax^2", "f(x)", "f(t+1)", "f(3)", "g(x,y):x-y", "g(x,1)", "g(x,z)", "y=f(x)"
        ).lines
        #expect(lines[2].curve == (try Self.height(#"["mul",2,["pow","x",2]]"#)))
        #expect(lines[3].curve == (try Self.height(#"["mul",2,["pow",["add","t",1],2]]"#, over: "t")))
        #expect(lines[4].curve == .none(.noFreeName))
        #expect(lines[6].curve == (try Self.height(#"["add","x",["mul",-1,1]]"#)))
        #expect(lines[7].curve == .none(.freeNames([try VariableTests.name("x"), try VariableTests.name("z")])))
        #expect(lines[8].curve == lines[2].curve)
        #expect(lines[1].curve == lines[2].curve && lines[5].curve == .none(.notAHeight))
        let offered = [false, true, true, true, false, false, true, false, true]
        #expect(lines.map(\.isOfferedPlot) == offered)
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
            #expect(defined.lines[2].plotSentence == refusal.sentence, "\(keys)")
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
    private func answered(_ expression: String, _ result: String, _ check: EngineResult.Check) async throws -> Line {
        let typed = try await Worksheet().typing(expression)
        #expect(typed.lines[0].curve == .waiting && !typed.lines[0].isOfferedPlot, "\(expression)")
        let answer = Answer.result(EngineResult(.init(try Typed.structure(result)), check: check))
        return typed.answering(typed.lines[0].id, try WorksheetModelTests.simplify(expression), with: answer).lines[0]
    }

    @Test func aLineThatHoldsATemplateTheEngineWorksOutHasTheCurveOfItsAnswer() async throws {
        for (expression, result) in Self.unchecked {
            let line = try await answered(expression, result, .unchecked)
            #expect(line.curve == (try Self.height(result)) && line.isOfferedPlot, "\(expression)")
        }
        for (expression, result) in Self.checked {
            for check in [EngineResult.Check.symbolic, .numeric] {
                let line = try await answered(expression, result, check)
                #expect(line.curve == (try Self.height(result)) && line.isOfferedPlot, "\(expression)")
            }
            let line = try await answered(expression, result, .unchecked)
            #expect(line.curve == .none(.unchecked) && !line.isOfferedPlot, "\(expression)")
        }
    }

    @Test func aLineThatHoldsATemplateAndHasNoAnswerInOneNameIsNotOfferedPlot() async throws {
        let derivative = #"["derivative",["mul","a",["pow","x",2]],"x"]"#
        let square = #"["derivative",["pow","x",2],"x"]"#
        let typed = try await Worksheet().typing(
            derivative, #"["eq","y",\#(square)]"#, #"["eq",\#(square),2]"#)
        #expect(typed.lines[1].curve == .none(.notWorkedOut) && !typed.lines[1].isOfferedPlot)
        #expect(typed.lines[2].curve == .none(.notAHeight))
        let request = try WorksheetModelTests.simplify(derivative)
        let names = [try VariableTests.name("a"), try VariableTests.name("x")]
        let answers: [(Answer, LineCurve)] = [
            (.failed(.couldNotDoThis), .none(nil)),
            (
                .result(EngineResult(.init(try Typed.structure(#"["mul",2,"a","x"]"#)), check: .unchecked)),
                .none(.freeNames(names))
            ),
            (.result(EngineResult(.init(try Typed.structure("3")), check: .unchecked)), .none(.noFreeName)),
        ]
        for (answer, curve) in answers {
            let line = typed.answering(typed.lines[0].id, request, with: answer).lines[0]
            #expect(line.curve == curve && !line.isOfferedPlot, "\(answer)")
        }
        #expect(typed.stopping(typed.lines[0].id, request).lines[0].curve == .none(nil))
    }

    @Test func aLineABadgeMadeHasTheCurveOfItsResultIfThatIsAnExpression() async throws {
        let square = try Typed.structure(#"["pow","x",2]"#)
        let typed = try await Worksheet().typing(#"["pow","x",2]"#)
        for (result, curve) in [
            (#"["mul",2,"x"]"#, try Self.height(#"["mul",2,"x"]"#)), ("2", .none(.noFreeName)),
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
