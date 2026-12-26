import SwiftUI

/// White at a part of its strength, over whatever it is drawn on: what is said
/// beside the maths, and the rules and edges between things. With Increase
/// Contrast each is `strong`.
struct Quiet: ShapeStyle, Hashable {
    let opacity: Double
    let strong: Double

    /// Words beside the maths, as a line's sentence, and the mark of an answer
    /// that is the same as its line.
    static let words = Self(opacity: 0.5, strong: 0.75)
    /// Words in the bubble of tools, which is lighter than a line's ground.
    static let wordsOnTools = Self(opacity: 0.6, strong: 0.85)
    /// The rule beside a section's title.
    static let divider = Self(opacity: 0.2, strong: 0.5)
    /// The rule between two lines.
    static let rule = Self(opacity: 0.12, strong: 0.35)
    /// The rule between two tools.
    static let toolRule = Self(opacity: 0.22, strong: 0.5)
    /// The edge of the edited line's card, there only with Increase Contrast.
    static let cardEdge = Self(opacity: 0, strong: 0.4)
    /// The ring a brighter part of turns along, and the edge of a notice.
    static let ring = Self(opacity: 0.25, strong: 0.5)

    func color(isStrong: Bool) -> Color { .white.opacity(isStrong ? strong : opacity) }

    func resolve(in environment: EnvironmentValues) -> Color {
        color(isStrong: environment.colorSchemeContrast == .increased)
    }
}
