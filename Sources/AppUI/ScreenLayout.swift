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
    /// In regular width and wider than tall, the lines and the keypad beside
    /// the graph.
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

    var showsKeypad: Bool { self != .linesOverGraph }

    /// Whether the graph still shows once a line is touched to be edited. In
    /// compact width it gives the keypad its place back, so the keypad is
    /// never out of reach of the line it edits. A line lifted to be plotted
    /// is not edited.
    var keepsGraphForEditing: Bool { self != .linesOverGraph }

    /// The height the keypad takes of a space `width` by `height` points, or the
    /// graph in its place; the lines have the rest. With the graph above the lines a keypad
    /// of six rows takes less, so there is room for both; one of four rows is
    /// as tall as it needs to be.
    func keypadHeight(width: Double, height: Double) -> Double {
        let share = height * (self == .graphOverLines ? 0.47 : 0.62)
        let across = self == .besideGraph ? width * (1 - Self.graphShareBeside) : width
        return min(share, KeypadArrangement(width: across).height ?? share)
    }

    /// The part of the height above the keypad the graph takes when it is
    /// above the lines, and of the width when it is beside them.
    static let graphShareAbove = 0.5
    static let graphShareBeside = 0.5
}
