import SwiftUI

/// Puts the bubble of tools beside the view it is on, the edited line's row:
/// above it where there is room in the lines' own space, and otherwise beneath.
/// The bubble is drawn beside the row and takes no room of its own, so the row
/// stays where it is as the bubble comes or goes, and the lines on that side move
/// away from it for as long as it is there (`GivesWay`), so it is over none of
/// them, but for one beneath where they would go out of view. It is a part of the
/// row, so it moves with it as the lines scroll and VoiceOver reads it after what
/// is in the row. It comes with a fade, and grows from the line but for Reduce
/// Motion.
struct BesideLine: ViewModifier {
    let tools: [LineTool]
    /// Where the lines read how far they move, for the row of the edited line, and
    /// `nil` for any other.
    var edited: EditedRow?
    /// Where the row is, or `nil` before that is known.
    @State private var row: Row?
    @ScaledMetric(relativeTo: .callout) private var textLine = 21.0
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// The bands of a phone's folds, in the worksheet's space.
    @Environment(\.folds) private var folds
    @Environment(\.linesFade) private var fade

    /// The space the lines have, the row that asks what goes in place of a name
    /// among them, and that of the lines, the keypad and the graph.
    enum Space: Hashable { case lines, worksheet }

    /// A row's size, where its maths is in it, and where the lines' space and the
    /// folds are, in points from its top at its leading edge.
    private struct Row: Equatable {
        let size: CGSize
        let maths: ClosedRange<Double>?
        let lines: ClosedRange<Double>
        let folds: [CGRect]
    }

    func body(content: Content) -> some View {
        let height = ToolsBubble.height(ofText: textLine)
        // `nil` with none of the row on screen.
        let place =
            tools.isEmpty
            ? nil
            : row.flatMap { row in
                BubblePlace(
                    beside: row.size, maths: row.maths, caret: edited?.height?.caret,
                    after: edited?.heightBefore ?? 0, in: row.lines, folds: row.folds, height: height)
            }
        content
            .backgroundPreferenceValue(MathsPlace.self) { maths in
                Color.clear.onGeometryChange(for: Row?.self) { [folds, fade] row in
                    guard let lines = row.bounds(of: .named(Space.lines)) else { return nil }
                    let corner = row.bounds(of: .named(Space.worksheet))?.origin ?? .zero
                    return Row(
                        size: row.size, maths: maths.map { row[$0] }.map { $0.minY...$0.maxY },
                        lines: min(lines.minY + fade, lines.maxY)...lines.maxY,
                        folds: folds.map { $0.offsetBy(dx: corner.x, dy: corner.y) })
                } action: {
                    row = $0
                }
            }
            // A row says 0 as its line begins to be edited, and nothing once it is not.
            .onChange(of: edited == nil ? nil : place?.givenWay ?? 0, initial: true) { _, points in
                if let points { edited?.givenWay = points }
            }
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    if let place {
                        ToolsBubble(tools: tools, height: height)
                            .frame(maxWidth: place.width - 2 * LineGround.margin, alignment: .leading)
                            .offset(y: place.down)
                            .accessibilitySortPriority(-1)
                            .transition(
                                .asymmetric(insertion: insertion(isAbove: place.down < 0), removal: .identity))
                    }
                }
                .padding(.horizontal, LineGround.margin)
                .animation(.easeOut(duration: 0.15), value: tools.isEmpty)
            }
    }

    private func insertion(isAbove: Bool) -> AnyTransition {
        reducesMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.92, anchor: isAbove ? .bottom : .top))
    }
}

/// Moves what is above the edited line up, or what is beneath it down, for the
/// bubble beside that line to have the room, and back as it goes. What is moved is
/// drawn there and touched there, and takes its room where it was, so the edited
/// line stays where it is and the list scrolls as it did.
struct GivesWay: ViewModifier {
    let edited: EditedRow
    /// Whether it is above the edited line, or `nil` for that line.
    let isAbove: Bool?
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func body(content: Content) -> some View {
        let points = isAbove.map { $0 ? min(0, edited.givenWay) : max(0, edited.givenWay) } ?? 0
        content.animation(reducesMotion ? nil : .easeOut(duration: 0.15)) { $0.offset(y: points) }
    }
}

/// Where a line's maths is, apart from its answer.
struct MathsPlace: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension EnvironmentValues {
    /// The bands of a phone's folds, in the space of the lines, the keypad and the
    /// graph.
    @Entry var folds: [CGRect] = []
}
