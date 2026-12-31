import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// Plot gives each other name a line needs a value of 1, above the first
/// line that needs it, in one step, and is not offered where that would take
/// something away.
@Suite(.timeLimit(.minutes(1)))
struct PlotOfferTests {
    /// What each line says once `line` of the lines typed is plotted, with
    /// the names defined spelt `a := 1`.
    private static func plotted(
        _ index: Int, of keys: [String]
    ) async throws -> (worksheet: Worksheet, says: [String]) {
        let typed = try await typing(keys)
        let worksheet = try await typed.changing(.plotLine(typed.lines[index].id))
        let new = worksheet.lines.filter { typed.line($0.id) == nil }.map(\.id)
        let says = worksheet.lines.map { line in
            new.contains(line.id) ? Slider(line).map { "\($0.name.text) := \($0.value.text)" } ?? "?" : "line"
        }
        return (worksheet, says)
    }

    private static func typing(_ keys: [String]) async throws -> Worksheet {
        var typed = Worksheet()
        for line in keys { typed = try await typed.keying(line) }
        return typed
    }

    @Test func eachNameIsDefinedAboveTheFirstLineThatNeedsIt() async throws {
        for (keys, says) in [
            (["ax+b"], ["a := 1", "b := 1", "line"]), (["5", "y=ax"], ["line", "a := 1", "line"]),
            // Straight above the line would be below where it is used.
            (["b:a", "7", "b*x"], ["a := 1", "line", "line", "line"]),
            (["f(x):ax", "f(x)"], ["a := 1", "line", "line"]),
            (["b:a", "b*x+c*a"], ["a := 1", "line", "c := 1", "line"]),
        ] {
            let index = keys.count - 1
            let (worksheet, found) = try await Self.plotted(index, of: keys)
            #expect(found == says, "\(keys)")
            let line = try #require(worksheet.lines.last)
            #expect(line.plot == 0 && !worksheet.isOfferedPlot(line.id), "\(keys)")
            guard case .height(let height) = line.curve else {
                Issue.record("\(keys) has no curve")
                continue
            }
            #expect(height.variable == Name("x") && Measure(height.expression).free == [Name("x")!], "\(keys)")
        }
    }

    /// An equation or an inequality in x and y needs every other name.
    @Test func anEquationInXAndYHasEachOtherNameDefined() async throws {
        for keys in ["x^2>+y^2>=r", "y<ax+b"] {
            let typed = try await Self.typing([keys])
            #expect(typed.isOfferedPlot(typed.lines[0].id), "\(keys)")
            let (worksheet, says) = try await Self.plotted(0, of: [keys])
            #expect(says == (keys.contains("r") ? ["r := 1"] : ["a := 1", "b := 1"]) + ["line"], "\(keys)")
            guard case .plane(let plane) = worksheet.lines.last?.curve else {
                Issue.record("\(keys) has no curve")
                continue
            }
            #expect(Set(Measure(plane.expression).free) == Set(Plot.axes), "\(keys)")
            #expect(plane.comparison == (keys.contains("<") ? .less : nil))
            // Another line's name is not taken for a curve's to be lost.
            let circle = try #require(worksheet.lines.last?.id)
            let taken = try worksheet.applying(.unplotLine(circle))
            #expect(taken.isOfferedPlot(circle))
        }
    }

    @Test func theCurveOfAFunctionsDefinitionIsOverItsParameterWhateverElseItHolds() async throws {
        let (worksheet, says) = try await Self.plotted(0, of: ["f(t):at+b"])
        #expect(says == ["a := 1", "b := 1", "line"])
        guard case .height(let height) = worksheet.lines[2].curve else {
            Issue.record("f has no curve")
            return
        }
        #expect(height.variable == Name("t"))
    }

    @Test func definingTheNamesAndPlottingIsOneStepAndUndoGivesBackEveryAnswer() async throws {
        let root = #"["sqrt","a"]"#
        let typed = try await Worksheet().keying("ax").typing(root)
        let request = try WorksheetModelTests.simplify(root)
        let answer = Answer.result(EngineResult(.init(try Typed.structure(root)), check: .unchecked))
        let answered = typed.answering(typed.lines[1].id, request, with: answer)
        #expect(answered.lines[1].state == .answered(answer, for: request))
        let plotted = try History(answered).applying(.plotLine(typed.lines[0].id))
        #expect(plotted.present.lines[2].state == .waiting(try WorksheetModelTests.simplify(#"["sqrt",1]"#)))
        #expect(plotted.depth == 1)
        let undone = try #require(plotted.undone())
        #expect(undone.present.sections == answered.sections)
        #expect(undone.redone()?.present.sections == plotted.present.sections)
    }

    @Test func plotIsNotOfferedWhereAValueWouldTakeSomethingAwayAndSaysWhy() async throws {
        let (nameA, nameT) = (Name("a")!, Name("t")!)
        for (keys, refusal) in [
            (["x+y"], PlotRefusal.isAnAxis(Name("y")!)), (["f(t):x*t"], .isAnAxis(Name("x")!)),
            (["a*x", "a:5"], .definedBelow(nameA)), (["a*x", "a:3+"], .definedBelow(nameA)),
            (["a*x", "a(b):b"], .definedBelow(nameA)),
        ] {
            let typed = try await Self.typing(keys)
            #expect(!typed.isOfferedPlot(typed.lines[0].id), "\(keys)")
            #expect(throws: ChangeRefusal.notOffered) { try typed.applying(.plotLine(typed.lines[0].id)) }
            var kept = typed
            kept.sections[0].lines[0].plot = 0
            #expect(kept.plotSentence(of: typed.lines[0].id) == refusal.sentence, "\(keys)")
        }
        // What it says to do of an axis is enough.
        let given = try await Self.typing(["y:1", "x+y"])
        #expect(given.isOfferedPlot(given.lines[1].id))
        // Each has a curve that a value for t would take away.
        for below in [["t^2"], ["c:t", "c"], ["y=2t"]] {
            var typed = try await Self.typing(["a*t+x"] + below)
            let last = try #require(typed.lines.last?.id)
            #expect(typed.isOfferedPlot(typed.lines[0].id), "\(below)")
            typed = try typed.applying(.plotLine(last))
            #expect(!typed.isOfferedPlot(typed.lines[0].id), "\(below)")
            typed.sections[0].lines[0].plot = 1
            #expect(typed.plotSentence(of: typed.lines[0].id) == PlotRefusal.neededByAnother(nameT).sentence)
        }
        // t is that function's own, so its curve stays.
        var typed = try await Self.typing(["a*t+x", "f(t):t^2"])
        typed = try typed.applying(.plotLine(typed.lines[1].id))
        #expect(typed.isOfferedPlot(typed.lines[0].id))
    }

    @Test func aNameTheLineDifferentiatesOrIntegratesByIsNotGivenAValue() async throws {
        let derivative = #"["derivative",["mul",["pow","a",2],"x"],"a"]"#
        let answer = Answer.result(EngineResult(.init(try Typed.structure(#"["mul",2,"a","x"]"#)), check: .symbolic))
        for keys in [[], ["b"]] {
            // On the line itself, or on a definition it uses.
            let expression = keys.isEmpty ? derivative : #"["define","b",\#(derivative)]"#
            var typed = try await Worksheet().typing(expression)
            typed = typed.answering(typed.lines[0].id, try WorksheetModelTests.simplify(derivative), with: answer)
            for line in keys { typed = try await typed.keying(line) }
            let last = try #require(typed.lines.last)
            #expect(!typed.isOfferedPlot(last.id))
            typed.sections[0].lines[typed.lines.count - 1].plot = 0
            #expect(typed.plotSentence(of: last.id) == PlotRefusal.isAVariable(Name("a")!).sentence)
        }
    }

    /// `f(2)` uses the name through f, so below f it would mean two things.
    @Test func aDefinitionGoesAboveOneThatALineFurtherDownUses() async throws {
        for (keys, says) in [
            (["f(x):ax^2", "ax", "f(2)"], ["a := 1", "line", "line", "line"]),
            (["c:a", "ax", "c+1"], ["a := 1", "line", "line", "line"]),
            (["b:a", "c:b", "ax", "c+1"], ["a := 1", "line", "line", "line", "line"]),
            // No line below uses c, and it is left as it is.
            (["c:a", "ax", "5"], ["line", "a := 1", "line", "line"]),
        ] {
            let (worksheet, found) = try await Self.plotted(keys.firstIndex(of: "ax")!, of: keys)
            #expect(found == says, "\(keys)")
            #expect(!worksheet.lines.contains { if case .refused = $0.state { true } else { false } }, "\(keys)")
        }
    }

    /// The derivative by a, below, comes to something only while a is a name.
    @Test func plotIsNotOfferedWhereALineBelowWouldBeRefused() async throws {
        let typed = try await Worksheet().keying("ax").typing(#"["derivative",["pow","a",2],"a"]"#)
        #expect(!typed.isOfferedPlot(typed.lines[0].id))
        var kept = typed
        kept.sections[0].lines[0].plot = 0
        #expect(kept.plotSentence(of: typed.lines[0].id) == PlotRefusal.answersAnother(Name("a")!).sentence)
        kept.sections[0].lines.swapAt(0, 1)
        #expect(kept.worked().isOfferedPlot(typed.lines[0].id))
    }

    @Test func aPlottedLineThatLosesAValueIsOfferedPlotAgainAndNothingIsDefinedMeanwhile() async throws {
        let typed = try await Worksheet().keying("5", "a*x")
        let line = typed.lines[1].id
        let plotted = try await typed.changing(.plotLine(typed.lines[1].id))
        #expect(!plotted.isOfferedPlot(line))
        let removed = try await plotted.changing(.removeLine(plotted.lines[1].id))
        #expect(removed.lines.count == 2 && removed.isOfferedPlot(line))
        #expect(removed.plotSentence(of: line) == "a has no value here. Plot this again to give it one.")
        let edited = try await removed.changing(.editLine(line, try Keyed.tree("a*x+c")))
        #expect(edited.lines.count == 2 && edited.isOfferedPlot(line))
        let again = try await edited.changing(.plotLine(line))
        #expect(again.sliders.map(\.name.text) == ["a", "c"] && again.line(line)?.plot == 0)
        #expect(again.plotSentence(of: line) == nil)
    }

    @Test func aNameDefinedInAnotherSectionHasNoValueHereAndIsDefinedHere() async throws {
        let typed = try await Worksheet().keying("a:5")
            .applying(.insertSection(title: "", index: 1)).keying("a*x")
        let plotted = try await typed.changing(.plotLine(typed.lines[1].id))
        #expect(plotted.sections.map(\.lines.count) == [1, 2] && plotted.sliders.map(\.value.text) == ["1"])
        #expect(plotted.sliders.map(\.id) == [plotted.sections[1].lines[0].id])
    }

    /// The name of a sum's own variable is given a value outside it.
    @Test func aNameThatIsAlsoATemplatesVariableIsDefinedForWhereItIsFree() async throws {
        let typed = try await Worksheet().typing(#"["add",["sum",["mul","a","x"],"a",1,3],"a"]"#)
        let request = try #require(typed.asking.first?.request)
        let result = Answer.result(
            EngineResult(.init(try Typed.structure(#"["add",["mul",6,"x"],"a"]"#)), check: .unchecked))
        let answered = typed.answering(typed.lines[0].id, request, with: result)
        let plotted = try answered.applying(.plotLine(typed.lines[0].id))
        #expect(plotted.sliders.map(\.name.text) == ["a"] && plotted.lines[1].curve == .waiting)
        #expect(plotted.lines[1].reading == (try Typed.structure(#"["add",["sum",["mul","a","x"],"a",1,3],1]"#)))
    }

    @Test func tenNamesAreDefinedAtOnceAndNoneWhenThereIsNoRoom() async throws {
        let names = "abcdfghjkl".map(String.init)
        let typed = try await Worksheet().keying(names.joined(separator: "+") + "+x")
        let plotted = try await typed.changing(.plotLine(typed.lines[0].id))
        #expect(plotted.lines.count == 11 && plotted.sliders.map(\.name.text) == names)
        var full = typed
        for _ in 1..<(Worksheet.maximumLines - 9) {
            full.sections[0].lines.append(
                Line(id: LineID(try full.makeIdentity()), expression: .empty, origin: nil))
        }
        #expect(full.lineCount == Worksheet.maximumLines - 9 && !full.isOfferedPlot(typed.lines[0].id))
        full.sections[0].lines[0].plot = 0
        #expect(full.plotSentence(of: typed.lines[0].id) == PlotRefusal.noRoom(Name("a")!).sentence)
        full.sections[0].lines.removeLast()
        #expect(full.isOfferedPlot(typed.lines[0].id))
    }
}
