import SwiftUI
import Worksheet

/// What a line's row is drawn on. The edited line is in a card, a little
/// lighter than the ground, which has an edge with Increase Contrast, and any
/// other has a thin rule above it where `isRuled`. The row's margins are the
/// same either way, so its maths is in one place whichever line is edited, and
/// they are part of the row, so a list that scrolls to the edited line shows
/// all of its card.
struct LineGround: ViewModifier {
    let isEdited: Bool
    let isRuled: Bool
    let pointSize: Double

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Self.inset)
            .padding(.vertical, TouchReach.row(pointSize: pointSize))
            .background {
                if isEdited { RoundedRectangle(cornerRadius: 12).fill(Self.lighter).strokeBorder(Quiet.cardEdge) }
            }
            .overlay(alignment: .top) {
                if isRuled { Rectangle().fill(Quiet.rule).frame(height: 1).accessibilityHidden(true) }
            }
            .padding(.horizontal, Self.margin)
    }

    /// The lines of a section with a rule above them: each but the first, which
    /// has the section's divider or nothing over it, the edited one, and the
    /// one after it, as the card's edge is there.
    static func ruled(_ lines: [LineID], editing: LineID) -> Set<LineID> {
        Set(zip(lines, lines.dropFirst()).filter { $0 != editing && $1 != editing }.map(\.1))
    }

    /// The space beside the card, and from its edge to what is in it: together
    /// the system's margin, which what else is in the list has.
    static let margin = 6.0
    private static let inset = 10.0
    static let lighter = Color.white.opacity(0.07)
}
