import ExpressionCore
import Testing

@testable import Worksheet

/// A line removed and the worksheet cleared, each one step to undo, which
/// gives back the lines as they were.
@Suite(.timeLimit(.minutes(1)))
struct RemovalTests {
    /// `a := 2` with a range of its own, `a·x` plotted, `a + 1`, and a
    /// section "B" with `7` alone in it.
    private static func worksheet() async throws -> Worksheet {
        let plotted = try await SliderTests.plotted(["a:2", "a*x", "a+1"], [1])
        return try await plotted.changing(.setRange(plotted.lines[0].id, try SliderRange(from: "0", to: "5")))
            .changing(.insertSection(title: "B", index: 1)).typing("7")
    }

    private static func undone(
        _ worksheet: Worksheet, _ change: Change
    ) throws -> (after: Worksheet, undone: Worksheet?) {
        let history = try History(worksheet).applying(change)
        #expect(history.depth == 1)
        return (history.present, history.undone()?.present)
    }

    @Test func aLineGoesWithItsCurveOrItsSliderAndAnUndoGivesBackBoth() async throws {
        let worksheet = try await Self.worksheet()
        let ids = worksheet.lines.map(\.id)
        let line = try Self.undone(worksheet, .removeLine(ids[1]))
        #expect(line.after.lines.map(\.id) == [ids[0], ids[2], ids[3]] && line.after.sliders.isEmpty)
        #expect(line.after.lines.allSatisfy { $0.plot == nil } && line.undone?.sections == worksheet.sections)
        let definition = try Self.undone(worksheet, .removeLine(ids[0]))
        #expect(definition.after.lines.map(\.id) == Array(ids[1...]) && definition.after.sliders.isEmpty)
        #expect(definition.undone?.sections == worksheet.sections && definition.undone?.sliders == worksheet.sliders)
        // `a + 1` had an answer, and asks again with no value for a.
        #expect(definition.after.lines[1].state != worksheet.lines[2].state)
    }

    @Test func theOnlyLineUnderADividerTakesTheDividerInTheSameStep() async throws {
        let worksheet = try await Self.worksheet()
        let last = try Self.undone(worksheet, .removeLine(worksheet.lines[3].id))
        #expect(last.after.sections.map(\.id) == [worksheet.sections[0].id])
        #expect(last.undone?.sections == worksheet.sections)
        // So does the only line above it.
        let two = try await Worksheet().typing("1").changing(.insertSection(title: "B", index: 1)).typing("2")
        let first = try Self.undone(two, .removeLine(two.lines[0].id))
        #expect(first.after.sections.map(\.title) == ["B"] && first.after.lines.map(\.id) == [two.lines[1].id])
    }

    @Test func theOnlyLineIsReplacedByAnEmptyOneAndAnEmptyOneIsNotRemoved() async throws {
        let plotted = try await SliderTests.plotted(["x*x"], [0])
        let removed = try Self.undone(plotted, .removeLine(plotted.lines[0].id))
        let line = try #require(removed.after.lines.first)
        #expect(removed.after.lines.count == 1 && line.expression == .empty && line.plot == nil)
        #expect(line.id != plotted.lines[0].id && removed.undone?.sections == plotted.sections)
        #expect(plotted.canRemove(plotted.lines[0].id) && !removed.after.canRemove(line.id))
        // One emptied keeps its curve's mark, which removing it takes.
        let emptied = try plotted.applying(.editLine(plotted.lines[0].id, .empty))
        #expect(emptied.canRemove(plotted.lines[0].id) && !emptied.canRemove(LineID(99)))
    }

    @Test func clearingLeavesOneEmptyLineAndAnUndoGivesBackEveryLine() async throws {
        let worksheet = try await Self.worksheet()
        let cleared = try Self.undone(worksheet, .clear)
        #expect(cleared.after.sections.map(\.title) == [""] && cleared.after.lines.map(\.expression) == [.empty])
        #expect(cleared.after.sliders.isEmpty && cleared.after.lines[0].plot == nil && !cleared.after.canClear)
        #expect(cleared.undone?.sections == worksheet.sections && cleared.undone?.sliders == worksheet.sliders)
        let titled = try cleared.after.applying(.retitleSection(cleared.after.sections[0].id, title: "B"))
        #expect(worksheet.canClear && titled.canClear && Worksheet().canClear)
        #expect(try await cleared.after.typing("1").canClear)
    }

    @Test func theKeypadGoesToTheLineBeforeOneRemovedAndFromTheFirstToTheNext() async throws {
        let worksheet = try await Self.worksheet()
        let ids = worksheet.lines.map(\.id)
        #expect(ids.map { worksheet.neighbour(of: $0)?.id } == [ids[1], ids[0], ids[1], ids[2]])
        #expect(ids.map { worksheet.neighbour(of: $0)?.isBefore } == [false, true, true, true])
        let one = try await Worksheet().typing("1")
        #expect(one.neighbour(of: one.lines[0].id) == nil)
    }
}
