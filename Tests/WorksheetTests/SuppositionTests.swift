import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// Plot is judged by what each line is worked out from, though the lines a
/// value changes have no answer yet: a definition the engine works out, as
/// `b := 2t`, is on its way when Plot is to be offered or not.
struct SuppositionTests {
    /// The lines typed, each with the engine's answer beside it, or `nil` for
    /// one that asks nothing or has not come.
    private static func answered(_ lines: [(line: String, answer: String?)]) async throws -> Worksheet {
        var worksheet = Worksheet()
        for (line, answer) in lines {
            worksheet = try await worksheet.typing(line)
            let last = try #require(worksheet.lines.last)
            guard let answer, case .waiting(let request) = last.state else { continue }
            let result = EngineResult(.init(try Typed.structure(answer)), check: .symbolic)
            worksheet = worksheet.answering(last.id, request, with: .result(result))
        }
        return worksheet
    }

    private static func refusal(_ worksheet: Worksheet, _ index: Int) -> PlotRefusal? {
        if case .refused(let refusal) = worksheet.plotOffer(for: worksheet.lines[index].id) { refusal } else { nil }
    }

    private static let twice = (line: #"["define","b",["mul",2,"t"]]"#, answer: #"["mul",2,"t"]"#)

    @Test func anotherCurveIsNotLostThroughADefinitionTheEngineWorksOut() async throws {
        for (last, isLost) in [(#"["mul","b","t"]"#, true), (#"["pow","k",2]"#, false)] {
            for twice in [Self.twice.answer, nil] {
                var typed = try await Self.answered([
                    (#"["mul","t","x"]"#, #"["mul","t","x"]"#), (Self.twice.line, twice), (last, nil),
                ])
                typed.sections[0].lines[2].plot = 0
                #expect(typed.isOfferedPlot(typed.lines[0].id) != isLost, "\(last) \(twice ?? "waits")")
                #expect(Self.refusal(typed, 0) == (isLost ? .neededByAnother(Name("t")!) : nil))
            }
        }
    }

    @Test func aNameTheLineDifferentiatesByIsGivenNoValueWhateverElseItUses() async throws {
        let typed = try await Self.answered([
            Self.twice,
            (
                #"["mul","b",["derivative",["mul",["pow","t",2],"x"],"t"]]"#,
                #"["mul",4,["pow","t",2],"x"]"#
            ),
        ])
        #expect(Self.refusal(typed, 1) == .isAVariable(Name("t")!))
    }

    /// a and t have no value, and it is t that can have none.
    @Test func theNameBlamedIsTheOneADefinitionDifferentiatesBy() async throws {
        let typed = try await Self.answered([
            (#"["define","b",["derivative",["pow","t",2],"t"]]"#, #"["mul",2,"t"]"#),
            (#"["mul","a","b","x"]"#, #"["mul",2,"a","t","x"]"#),
        ])
        #expect(Self.refusal(typed, 1) == .isAVariable(Name("t")!))
    }

    @Test func twoCurvesThatLostTheSameValueAreEachOfferedPlot() async throws {
        var typed = try await Self.answered([
            (#"["define","b",["mul","a",["pow","x",2]]]"#, #"["mul","a",["pow","x",2]]"#),
            (#"["add","b",1]"#, #"["add",["mul","a",["pow","x",2]],1]"#),
        ])
        for index in 0...1 { typed.sections[0].lines[index].plot = index }
        #expect(typed.isOfferedPlot(typed.lines[0].id) && typed.isOfferedPlot(typed.lines[1].id))
    }

    /// The derivative of ax + c is a, so 1 over x once a is, whatever c is.
    /// A sum that comes to one number from several names is over none.
    @Test func aLevelLineIsOverTheNameItsQuestionDifferentiatesBy() async throws {
        let derivative = #"["derivative",["add",["mul","a","x"],"c"],"x"]"#
        let typed = try await Self.answered([(derivative, #""a""#)])
        let plotted = try typed.applying(.plotLine(typed.lines[0].id))
        #expect(plotted.sliders.map(\.name.text) == ["a"])
        let request = try #require(plotted.asking.last?.request)
        let one = Answer.result(EngineResult(.init(try Typed.structure("1")), check: .symbolic))
        let level = plotted.answering(plotted.lines[1].id, request, with: one)
        guard case .height(let height) = level.lines[1].curve else {
            Issue.record("the derivative has no curve")
            return
        }
        #expect(height.variable == Name("x"))
        #expect(height.expression == (try Typed.structure("1")))
        let integral = #"["add",["integral",["mul","a","x"],"x",0,1],["mul",0,"c"],["mul",0,"k"]]"#
        let number = try await Self.answered([(integral, #"["div","a",2]"#)])
        #expect(Self.refusal(number, 0) == .noFreeName)
    }
}
