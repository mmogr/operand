import SwiftUI

/// Puts the bubble of tools beside the view it is on, the edited line's row:
/// above it where there is room in the lines' own space, and otherwise beneath.
/// The bubble is drawn over the rows there and takes no room of its own, so no
/// line moves as it comes or goes, and it is a part of the row, so it moves with
/// it as the lines scroll and VoiceOver reads it after what is in the row. It
/// comes with a fade, and grows from the line but for Reduce Motion.
struct BesideLine: ViewModifier {
    let tools: [LineTool]
    /// Where the bubble goes, or `nil` with none of the row on screen.
    @State private var place: BubblePlace?
    @ScaledMetric(relativeTo: .callout) private var textLine = 21.0
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// The bands of a phone's folds, in the worksheet's space.
    @Environment(\.folds) private var folds

    /// The space the lines have, the row that asks what goes in place of a name
    /// among them, and that of the lines, the keypad and the graph.
    enum Space: Hashable { case lines, worksheet }

    func body(content: Content) -> some View {
        let height = ToolsBubble.height(ofText: textLine)
        content
            .backgroundPreferenceValue(MathsPlace.self) { maths in
                Color.clear.onGeometryChange(for: BubblePlace?.self) { [folds] row in
                    guard let lines = row.bounds(of: .named(Space.lines)) else { return nil }
                    let corner = row.bounds(of: .named(Space.worksheet))?.origin ?? .zero
                    return BubblePlace(
                        beside: row.size, maths: maths.map { row[$0] }.map { $0.minY...$0.maxY },
                        in: lines.minY...lines.maxY, folds: folds.map { $0.offsetBy(dx: corner.x, dy: corner.y) },
                        height: height)
                } action: {
                    place = $0
                }
            }
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    if !tools.isEmpty, let place {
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
