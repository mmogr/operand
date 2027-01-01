import Observation
import SwiftUI

/// How tall all the lines are, with what is above and beneath the list that scrolls
/// them, so that a graph in the keypad's place can have the rest
/// (`ScreenLayout.graphHeight(over:needing:in:)`).
@MainActor @Observable final class LinesRoom {
    /// The room for what the list scrolls. While a slider is dragged it is the most
    /// there was since the drag began: a value that is a fraction makes a row taller
    /// than a whole one, and the edge would go up and down with the finger.
    var content: Double { isSliding ? max(most, lines) : lines }
    /// Whether a slider is being dragged.
    var isSliding = false {
        didSet { if isSliding != oldValue { most = lines } }
    }
    /// How tall what the list scrolls is.
    private var lines = 0.0
    private var most = 0.0
    /// What there is besides the list: what is said of a failed save, and the row
    /// that asks what goes in place of a name.
    private(set) var besides = 0.0

    /// In whole points, so that no line is cut off by a part of one.
    var needed: Double { (content + besides).rounded(.up) }

    /// Takes `points` as how tall what the list scrolls is.
    func take(lines points: Double) { (lines, most) = (points, max(most, points)) }

    /// Takes `points` as what there is besides the list. One a point or less from what
    /// it was is the same: the list and its space are put on whole pixels each by
    /// itself, so their heights differ by a little less or more at each height the
    /// graph leaves them, and to go by that would move the edge for as long as it is
    /// there.
    func take(besides points: Double) {
        if abs(points - besides) > 1 { besides = points }
    }

    /// The space of the lines with all there is besides their list.
    nonisolated static let space = "all lines"
}

extension View {
    /// Keeps the height of this list, less that of the lines' space, in `room`. The
    /// two are read together, as one changes with the other.
    func besides(in room: LinesRoom) -> some View {
        onGeometryChange(for: Double.self) { list in
            (list.bounds(of: .named(LinesRoom.space))?.height).map { $0 - list.size.height } ?? 0
        } action: {
            room.take(besides: $0)
        }
    }
}

/// Keeps the height of the lines in `room`, with the margin of the list in which they
/// fade out, and whether a slider is dragged.
struct ContentHeight: ViewModifier {
    let session: Session
    let room: LinesRoom
    @Environment(\.linesFade) private var fade

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Double.self) { [fade] in
                $0.size.height + fade
            } action: {
                room.take(lines: $0)
            }
            .onChange(of: session.isSliding, initial: true) { room.isSliding = $1 }
    }
}
