import Keypad
import Testing

@testable import AppUI

/// The Variables button reads as a list of names and values, and VoiceOver
/// reads it as Variables.
struct WorksheetToolbarTests {
    @Test func theVariablesButtonIsAListLabelledVariables() {
        #expect(WorksheetToolbar.variables == "Variables")
        #expect(WorksheetToolbar.variablesIcon == "list.bullet.rectangle")
    }

    /// The keypad has a tab named More, so the menu has a name of its own.
    @Test func theMenusLabelIsNoTabs() {
        #expect(WorksheetToolbar.menu == "Worksheet menu")
        #expect(!KeypadTab.allCases.map(\.name).contains(WorksheetToolbar.menu))
    }
}
