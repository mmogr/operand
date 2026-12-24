import Keypad
import SwiftUI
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

    @Test func theBarIsAtTheSideWhereThatSideAloneIsInset() {
        func isAtTheSide(_ leading: Double, _ trailing: Double) -> Bool {
            WorksheetToolbar.isAtTheSide(EdgeInsets(top: 24, leading: leading, bottom: 34, trailing: trailing))
        }
        #expect(isAtTheSide(0, 84) && isAtTheSide(84, 0))
        #expect(!isAtTheSide(0, 0), "The bar is above the lines")
        #expect(!isAtTheSide(59, 59), "A phone on its side is inset at both")
    }
}
