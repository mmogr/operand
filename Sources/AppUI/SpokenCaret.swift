import Editor
import ExpressionCore
import SwiftUI

/// An element for VoiceOver on the caret of what the keypad edits, seen by no
/// one, as a double tap on the maths can only be at its middle. Swiping up or down
/// on it moves the caret a place on or back, and it has actions for what a double
/// tap, a tap elsewhere and the button at the line's end do. It takes no touch, and
/// is read after the maths.
struct SpokenCaret: ViewModifier {
    let session: Session
    /// Whether the caret is in this expression.
    let isHere: Bool
    /// How wide it is: as a finger is, about the caret.
    private static let width = 44.0

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(CaretPlace.self, alignment: .leading) { across in
            if isHere, let across {
                Color.clear
                    .frame(width: Self.width).frame(minHeight: Self.width)
                    .accessibilityElement()
                    .accessibilityLabel(Text("Cursor"))
                    .accessibilityValue(Text(session.editor.spokenPlace))
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: session.moveCaret(by: 1)
                        case .decrement: session.moveCaret(by: -1)
                        @unknown default: break
                        }
                    }
                    .accessibilityActions {
                        if session.editor.selection == nil {
                            Button("Select what is here") { session.selectBesideCaret() }
                            Button("Select line") { session.selectLine() }
                        } else {
                            Button("Select nothing") { session.selectNothing() }
                        }
                    }
                    // It can begin further left than maths narrower than it is.
                    .accessibilitySortPriority(-1)
                    .offset(x: across - Self.width / 2)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension Session {
    /// Moves the caret in what the keypad edits `steps` places on, or back.
    func moveCaret(by steps: Int) { editor.moveCaret(by: steps) }

    /// Selects the node beside the caret, as a second tap there does.
    func selectBesideCaret() { editor.selectBesideCaret() }

    /// Ends the selection, and leaves the caret where it is.
    func selectNothing() { editor.moveCaret(by: 0) }
}

extension Line {
    /// The line with the caret `steps` places on in the order they are read, or
    /// back, as far as there are places, and nothing selected.
    mutating func moveCaret(by steps: Int) {
        let places = tree.places
        guard let now = places.firstIndex(of: cursor) else { return }
        clearSelection()
        cursor = places[min(max(now + steps, 0), places.count - 1)]
    }

    /// What VoiceOver reads of the caret: what is selected, or where it is, as "in
    /// the denominator, after 3".
    var spokenPlace: String {
        guard let selection else { return tree.spokenPlace(of: cursor) }
        return selection.range.isEmpty ? "an empty box, selected" : "\(tree.spokenForm(of: selection)), selected"
    }
}
