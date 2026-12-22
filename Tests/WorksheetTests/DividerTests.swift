import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A divider before a line starts a new section there, with the line and
/// those after it, and the names start afresh; one undo takes it away.
struct DividerTests {
    @Test func aDividerMovesTheLineAndThoseAfterItToANewSectionWhereTheNamesStartAfresh() async throws {
        let typed = try await Worksheet().typing(#"["define","x",2]"#, #"["add","x",1]"#, "5")
        #expect(typed.lines[1].state == (try VariableTests.number(#"["add",2,1]"#)))
        let divided = try await typed.changing(.divideSection(before: typed.lines[1].id))
        #expect(divided.sections.count == 2)
        #expect(divided.sections[0].lines.map(\.id) == [typed.lines[0].id])
        #expect(divided.sections[1].lines.map(\.id) == [typed.lines[1].id, typed.lines[2].id])
        #expect(divided.sections[1].title.isEmpty && divided.sections[1].id.value == typed.nextIdentity)
        let request = EngineRequest(
            operation: .simplify, expression: try Typed.structure(#"["add","x",1]"#), arguments: [])
        #expect(divided.lines[1].state == .waiting(request))
    }

    @Test func aDividerBeforeASectionsFirstLineLeavesItEmptyAndMovesEveryLine() async throws {
        let typed = try await Worksheet().typing("1", "2")
        let divided = try typed.applying(.divideSection(before: typed.lines[0].id))
        #expect(divided.sections.map(\.lines.count) == [0, 2])
    }

    @Test func aDividerBeforeALineNotThereOrPastTheSectionsBoundIsRefused() throws {
        var worksheet = try Worksheet().applying(
            .insertLine(try Typed.tree("1"), origin: nil, section: Worksheet().sections[0].id, index: 0))
        #expect(throws: ChangeRefusal.noSuchLine(LineID(99))) {
            try worksheet.applying(.divideSection(before: LineID(99)))
        }
        while worksheet.sections.count < Worksheet.maximumSections {
            worksheet = try worksheet.applying(.insertSection(title: "", index: worksheet.sections.count))
        }
        #expect(throws: ChangeRefusal.tooManySections) {
            try worksheet.applying(.divideSection(before: worksheet.lines[0].id))
        }
    }

    @Test func oneUndoTakesADividerAway() async throws {
        let typed = try await Worksheet().typing("1", "2")
        let history = try History(typed).applying(.divideSection(before: typed.lines[1].id))
        #expect(history.present.sections.count == 2)
        #expect(try #require(history.undone()).present.sections == typed.sections)
    }
}
