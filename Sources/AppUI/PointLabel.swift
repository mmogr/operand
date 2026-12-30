import Editor
import EngineInterface
import Graph
import SwiftUI
import Worksheet

/// What is said of a place marked on the graph: all that it is, and its
/// coordinates once. Where more is marked than one curve's own points or one
/// meeting, each curve has its mark beside what the place is of it. A
/// coordinate is shown as a line's answer is, exact first where the engine has
/// that. A tap turns both to their next forms, as √2 to ≈ 1.414213562 and back.
/// A height that is not known is left out. What is too large for the graph
/// scrolls. Where both coordinates are known, the label held is lifted
/// (`LiftedPoint`), to be dropped on the worksheet's lines, and a button does
/// the same as the drop: under what is said, or where that is too tall for the
/// graph, and in the largest text sizes, a plus beside it.
struct PointLabel: View {
    let place: MarkedPlace
    let curves: [PlacedCurve]
    /// Adds the point to the worksheet.
    let add: () -> Void
    /// How many times it has been turned.
    @State private var turns = 0
    /// The size of its maths and its words, in points at the default text size.
    private static let pointSize = 17.0
    @TextScale private var textScale
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let lifted = LiftedPoint(place.point) { card.draggable(lifted) } else { card }
    }

    private var card: some View {
        ViewThatFits {
            if !textSize.isAccessibilitySize {
                ground {
                    VStack(alignment: .leading, spacing: 4) {
                        said
                        button { Text("Add to worksheet") }
                    }
                }
            }
            ground {
                HStack(spacing: 8) {
                    scrolling
                    button { Image(systemName: "plus").frame(minWidth: 20, minHeight: 30) }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { turns += 1 }
    }

    private func ground(@ViewBuilder _ words: () -> some View) -> some View {
        ReadoutCard(
            styles: Self.isShared(curves) || textSize.isAccessibilitySize ? [] : curves.map(\.style), words: words)
    }

    /// Adds the point, where its height is known.
    @ViewBuilder private func button(@ViewBuilder _ label: () -> some View) -> some View {
        if place.point.height != nil {
            Button(action: add, label: label).font(words).buttonStyle(.bordered)
                .accessibilityLabel(Text("Add to worksheet"))
        }
    }

    /// What is said, which scrolls only the way it is too long, as a view that
    /// scrolls takes all the room there is that way.
    private var scrolling: some View {
        ViewThatFits {
            said
            ViewThatFits(in: .vertical) {
                ScrollView(.horizontal) { said }
                ViewThatFits(in: .horizontal) {
                    ScrollView(.vertical) { said }
                    ScrollView([.horizontal, .vertical]) { said }
                }
            }
        }
    }

    /// What is said, one element to VoiceOver. It is no more than the words, so
    /// that VoiceOver finds what else is in the card.
    private var said: some View {
        let rows = Self.rows(of: place.point, turned: turns)
        let turnsOver = Self.turnsOver(place.point)
        return VStack(alignment: .leading, spacing: 2) {
            if Self.isShared(curves) { each } else { Text(place.title).font(words.bold()) }
            ForEach(rows, id: \.name) { row in
                // The maths has no baseline of text, as it can scroll.
                HStack(alignment: .center, spacing: 5) {
                    Text(row.form.isApproximate ? row.name : "\(row.name) =").font(words)
                    AnswerView(form: row.form, sentence: nil, pointSize: Self.pointSize, turn: nil)
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(Self.spokenTitle(place.title, of: curves, whichMeet: Self.meets(place)))
        )
        .accessibilityValue(Text(Self.spoken(rows)))
        .accessibilityAddTraits(turnsOver ? .isButton : [])
        .accessibilityHint(Text(turnsOver ? "Turns the coordinates to their next form." : ""))
        .accessibilityAction { turns += 1 }
    }

    /// That the curves meet, if they do, and then each with what the place is
    /// of it.
    private var each: some View {
        VStack(alignment: .leading, spacing: 2) {
            if Self.meets(place) { Text("Intersection").font(words.bold()) }
            ForEach(curves) { curve in
                HStack(spacing: 8) {
                    CurveMark(curve.style, isDrawn: true)
                    if let said = curve.words { Text(said).font(words) }
                }
            }
        }
    }

    /// Whether the curves are told apart in words: there are two or more, and
    /// the place is more than where they meet.
    nonisolated static func isShared(_ curves: [PlacedCurve]) -> Bool {
        curves.count > 1 && curves.contains { $0.words != nil }
    }

    nonisolated static func meets(_ place: MarkedPlace) -> Bool { place.points.contains { $0.curves.count > 1 } }

    /// "Root and minimum", or "Intersection. Curve blue, dashed: root and
    /// minimum. Curve amber, solid: root."
    nonisolated static func spokenTitle(_ title: String, of curves: [PlacedCurve], whichMeet: Bool) -> String {
        guard isShared(curves) else { return title }
        let each = curves.map { curve in
            "Curve \(curve.style.spoken)" + (curve.words.map { ": \($0.lowercased())" } ?? "")
        }
        return ((whichMeet ? ["Intersection"] : []) + each).joined(separator: ". ") + "."
    }

    private var words: Font { .system(size: Self.pointSize * textScale) }

    /// A coordinate as it is shown.
    struct Row: Equatable {
        let name: String
        let form: AnswerForm
    }

    /// The coordinates that are known, each in the form `turns` turns lead to.
    nonisolated static func rows(of point: GraphPoint, turned turns: Int) -> [Row] {
        [point.across, point.height].compactMap(\.self).compactMap {
            row($0.name.text, $0.value, turned: turns)
        }
    }

    /// The coordinate `name`, in the form `turns` turns lead to; `nil` where
    /// it has none that can be drawn.
    nonisolated static func row(_ name: String, _ value: EngineResult, turned turns: Int) -> Row? {
        let forms = value.answerForms()
        return forms.isEmpty ? nil : Row(name: name, form: forms[turns % forms.count])
    }

    /// Whether a tap changes anything.
    nonisolated static func turnsOver(_ point: GraphPoint) -> Bool {
        rows(of: point, turned: 0) != rows(of: point, turned: 1)
    }

    /// "x approximately 1.414213562, y 0".
    nonisolated static func spoken(_ rows: [Row]) -> String {
        rows.map { "\($0.name) \(AnswerView.spoken($0.form))" }.joined(separator: ", ")
    }
}
