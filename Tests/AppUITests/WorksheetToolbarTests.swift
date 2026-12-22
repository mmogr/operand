import Testing

@testable import AppUI

/// The Variables button reads as a list of names and values, and VoiceOver
/// reads it as Variables.
struct WorksheetToolbarTests {
    @Test func theVariablesButtonIsAListLabelledVariables() {
        #expect(WorksheetToolbar.variables == "Variables")
        #expect(WorksheetToolbar.variablesIcon == "list.bullet.rectangle")
    }
}
