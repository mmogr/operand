import Keypad

/// Where the lines, the keypad and the graph go: the one place that says so.
/// It follows the width class and the shape of the space, never a pose
/// (ADR 0005).
enum ScreenLayout: Hashable {
    /// The lines above the keypad, with no graph.
    case linesOverKeypad
    /// In compact width, the lines above the graph, which takes the keypad's
    /// place.
    case linesOverGraph
    /// In regular width and wider than tall, the graph, and at its trailing
    /// side the lines above the keypad.
    case besideGraph
    /// In regular width otherwise, the graph above the lines, above the
    /// keypad.
    case graphOverLines

    /// The layout of a space `width` by `height` points.
    init(isRegular: Bool, width: Double, height: Double, showsGraph: Bool) {
        self =
            switch (showsGraph, isRegular) {
            case (false, _): .linesOverKeypad
            case (true, false): .linesOverGraph
            case (true, true): width > height ? .besideGraph : .graphOverLines
            }
    }

    /// The height that a layout is chosen by. The system's keyboard makes the
    /// space `shown` shorter and must not turn the layout, which would take away
    /// the field being typed in. Its `inset` is as much taller, but not at once,
    /// so while a title is typed the height is at least `full`, that of the space
    /// with no such keyboard.
    static func height(shown: Double, inset: Double, full: Double?) -> Double {
        max(shown + inset, full ?? 0)
    }

    var showsKeypad: Bool { self != .linesOverGraph }

    /// Whether the graph still shows once a line is touched to be edited. In
    /// compact width it gives the keypad its place back, so the keypad is
    /// never out of reach of the line it edits. A line lifted to be plotted
    /// is not edited.
    var keepsGraphForEditing: Bool { self != .linesOverGraph }

    /// The height the keypad takes of a space `width` by `height` points, which is
    /// the least a graph in its place has; the lines have the rest. Its rows of keys and
    /// the room for one more share a part of the height, and that room is the
    /// lines' too. With the graph above the lines a keypad of six rows takes
    /// less, so there is room for both; one of four rows is as tall as it needs
    /// to be, and so is one beside the graph at a `fold`, so its digits are
    /// where they are with no graph.
    func keypadHeight(width: Double, height: Double, fold: ClosedRange<Double>? = nil) -> Double {
        let arrangement = KeypadArrangement(width: width - keypadStart(width: width, fold: fold))
        if self == .besideGraph, fold != nil {
            return min(arrangement.height(sharing: height * 0.65), arrangement.height)
        }
        let keys = arrangement.height(sharing: height * (self == .graphOverLines ? 0.47 : 0.62))
        return arrangement == .wide ? min(keys, arrangement.height) : keys
    }

    /// The height of a graph in the place of a keypad `keypad` points tall, in a space
    /// `height` tall whose lines need `lines` points: what they leave, and no less
    /// than the keypad has. It goes by nothing a slider or a curve changes.
    static func graphHeight(over keypad: Double, needing lines: Double, in height: Double) -> Double {
        max(keypad, height - lines)
    }

    /// Where the lines and the keypad start across a space `width` points wide,
    /// which a phone's `fold` may cross from top to bottom: after the graph, when
    /// it is beside them, and clear of the fold.
    func keypadStart(width: Double, fold: ClosedRange<Double>?) -> Double {
        self == .besideGraph ? fold?.upperBound ?? width / 2 : 0
    }

    /// Where the graph ends when it is beside the lines.
    static func graphEnd(width: Double, fold: ClosedRange<Double>?) -> Double {
        fold?.lowerBound ?? width / 2
    }

    /// The part of the height above the keypad the graph takes when it is
    /// above the lines.
    static let graphShareAbove = 0.45
}

extension WorksheetView {
    /// The line's font size in points for `width` points across, at the
    /// system's usual text size: a fourteenth of the width, so a line of some
    /// twenty characters fits, from 22 points, a little above the body text, to
    /// what the 382 points of a closed iPhone Duo give, about 27. More width
    /// then shows more of a line, and no larger maths.
    static func lineSize(width: Double) -> Double {
        min(max(width / 14, 22), 382 / 14)
    }
}
