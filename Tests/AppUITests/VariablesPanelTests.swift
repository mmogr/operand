import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// The Variables panel lists each section's names and values from the
/// worksheet, a failed definition with its sentence, and a tap on a name
/// sends the line that defines it.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct VariablesPanelTests {
    @Test func theNamesTypedAreListedWithTheirValuesAndATapSendsTheirLine() async throws {
        let session = try WorksheetSessionTests.pressing([
            "x", "defined as", "2", "execute", "y", "defined as", "1", "divide", "0", "execute", "x", "plus", "1",
        ])
        await session.settle()
        let sections = session.history.present.variables
        let names = try #require(sections.first).names
        #expect(names.map(\.name.text) == ["x", "y"])
        #expect(names[0].value?.content == (try WorksheetSessionTests.number("2")))
        #expect(names[1].value == nil && names[1].sentence == "This divides by zero.")
        #expect(names.map { VariablesPanel.spoken($0) } == ["2", "This divides by zero."])
        var revealed: [LineID] = []
        let panel = VariablesPanel(sections: sections) { revealed.append($0) }
        for name in names { panel.choose(name) }
        #expect(revealed == [session.lines[0].id, session.lines[1].id])
        #expect(ImageRenderer(content: panel.frame(width: 390, height: 600)).cgImage != nil)
    }

    @Test func aSectionWithNoTitleIsHeadedAsUntitledButNotOneAlone() {
        let untitled = SectionNames(section: SectionID(1), title: "", names: [])
        let named = SectionNames(section: SectionID(2), title: "Forces", names: [])
        #expect(VariablesPanel.heading(untitled, isAlone: false) == "Untitled section")
        #expect(VariablesPanel.heading(untitled, isAlone: true) == nil)
        #expect(VariablesPanel.heading(named, isAlone: false) == "Forces")
        #expect(VariablesPanel.heading(named, isAlone: true) == "Forces")
        let empty = VariablesPanel(sections: [untitled]) { _ in }
        #expect(ImageRenderer(content: empty.frame(width: 390, height: 600)).cgImage != nil)
    }
}
