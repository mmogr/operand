import ExpressionCore
import Testing

@testable import Worksheet

/// `EXE` moves to the line after, through sections, and on the last line
/// starts a new empty one, unless that line is empty.
struct ExecutionTests {
    @Test func onAnyLineButTheLastItMovesToTheLineAfterThroughSections() throws {
        var worksheet = try Worksheet().applying(.insertSection(title: "B", index: 1))
        for (section, expression) in [(0, "1"), (0, "2"), (1, "3")] {
            let id = worksheet.sections[section].id
            worksheet = try worksheet.applying(
                .insertLine(
                    try Typed.tree(expression), origin: nil, section: id,
                    index: worksheet.sections[section].lines.count))
        }
        let lines = worksheet.lines
        #expect(worksheet.execution(on: lines[0].id) == .edit(lines[1].id))
        #expect(worksheet.execution(on: lines[1].id) == .edit(lines[2].id))
    }

    @Test func onTheLastLineItStartsANewEmptyLineAfterItWhichOneUndoTakesAway() throws {
        let worksheet = try Worksheet().applying(
            .insertLine(try Typed.tree("1"), origin: nil, section: Worksheet().sections[0].id, index: 0))
        let section = worksheet.sections[0].id
        guard case .start(let change, section, 1) = worksheet.execution(on: worksheet.lines[0].id) else {
            Issue.record("no new line is started")
            return
        }
        let history = try History(worksheet).applying(change)
        let started = try #require(history.present.line(in: section, at: 1))
        #expect(started.expression == .empty && started.state == .empty && started.origin == nil)
        #expect(history.present.lines.count == 2)
        #expect(try #require(history.undone()).present.sections == worksheet.sections)
    }

    @Test func onAnEmptyLastLineOrALineNotThereItDoesNothing() throws {
        let worksheet = try Worksheet().applying(
            .insertLine(.empty, origin: nil, section: Worksheet().sections[0].id, index: 0))
        #expect(worksheet.execution(on: worksheet.lines[0].id) == .stay)
        #expect(worksheet.execution(on: LineID(99)) == .stay)
        #expect(worksheet.line(in: worksheet.sections[0].id, at: 1) == nil)
        #expect(worksheet.line(in: SectionID(99), at: 0) == nil)
    }
}
