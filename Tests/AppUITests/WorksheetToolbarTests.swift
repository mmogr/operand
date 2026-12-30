import Keypad
import SwiftUI
import Testing

@testable import AppUI

/// The Variables button reads as a list of names and values, and VoiceOver
/// reads it as Variables.
@MainActor
struct WorksheetToolbarTests {
    @Test func theVariablesButtonIsAListLabelledVariables() {
        #expect(WorksheetToolbar.variables == "Variables")
        #expect(WorksheetToolbar.variablesIcon == "list.bullet.rectangle")
    }

    /// The system calls the menu More, so no tab of the keypad has that name.
    @Test func theMenusLabelIsNoTabs() {
        #expect(WorksheetToolbar.menu == "More")
        #expect(!KeypadTab.allCases.map(\.name).contains(WorksheetToolbar.menu))
    }

    /// With neither the system draws and reads it as disabled.
    @Test func undoIsDrawnAsDisabledWhereItsMenuHasRedoAlone() {
        #expect(WorksheetToolbar.isSpent(canUndo: false, canRedo: true))
        #expect(!WorksheetToolbar.isSpent(canUndo: true, canRedo: true))
        #expect(!WorksheetToolbar.isSpent(canUndo: true, canRedo: false))
        #expect(!WorksheetToolbar.isSpent(canUndo: false, canRedo: false))
        #expect(WorksheetToolbar.nothingToUndo == "Undo, nothing to undo")
    }

    @Test func theBarIsAtTheSideWhereThatSideAloneIsInset() {
        func isAtTheSide(_ leading: Double, _ trailing: Double) -> Bool {
            WorksheetToolbar.isAtTheSide(EdgeInsets(top: 24, leading: leading, bottom: 34, trailing: trailing))
        }
        #expect(isAtTheSide(0, 84) && isAtTheSide(84, 0))
        #expect(!isAtTheSide(0, 0), "The bar is above the lines")
        #expect(!isAtTheSide(59, 59), "A phone on its side is inset at both")
    }
}
