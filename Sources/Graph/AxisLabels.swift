import Plotting
import SwiftUI

/// The grid's lines and where its labels go, in points. Labels are beside
/// their axis, or along the nearest edge when the axis is off the screen, and none
/// is under the dot of a marked point.
struct AxisLabels {
    struct Label: Equatable {
        let text: String
        let frame: CGRect
    }

    /// The marks' places, x's across and y's down.
    private(set) var columns: [CGFloat] = []
    private(set) var rows: [CGFloat] = []
    /// The axes' own places, when they are on the screen.
    let verticalAxis: CGFloat?
    let horizontalAxis: CGFloat?
    /// The labels, none over another and none off the screen.
    private(set) var labels: [Label] = []

    /// Whether each axis has two numbers at the least wherever the window is
    /// moved to, by which its scale is read.
    let showScale: Bool
    /// Whether the vertical axis has no number but 0 that is whole in the view.
    let isBare: Bool

    /// How far a number is from the edge of the view, and from another.
    private static let gap = 4.0
    /// How far it is from its axis, which is as far as the dot of a root or of a point
    /// that turns reaches from it, selected or not: it is never moved by one on it.
    private static let clearance = (down: 8.6, across: 10.5)

    /// The labels of `projection`'s window in text at the reader's size, which is
    /// `growth` times the usual one and as large as `measure` says, and how much
    /// smaller than that they are, 1 where they are not. A line of them is no
    /// more than an eighth of the view, so a number beside the origin leaves the
    /// curves there to be seen, and they are smaller again where that is what it
    /// takes for each axis to show its scale. They are never smaller than at the
    /// usual text size, at which they are as they are, but nearer one another in a view
    /// so low that its vertical axis would have none.
    static func fitting(
        _ projection: Projection, name: String? = nil, growth: Double, isUnder: (CGRect) -> Bool = { _ in false },
        measure: (String) -> CGSize
    ) -> (labels: Self, scale: Double) {
        let least = 1 / growth
        guard least < 1 else {
            let labels = Self(projection, name: name, isUnder: isUnder, measure: measure)
            guard labels.isBare else { return (labels, 1) }
            return (Self(projection, name: name, isTight: true, isUnder: isUnder, measure: measure), 1)
        }
        var scale = min(1, max(least, min(projection.size.width, projection.size.height) / 8 / measure("0").height))
        while true {
            for isTight in [false, true] {
                let labels = Self(projection, name: name, isTight: isTight, isUnder: isUnder) {
                    let size = measure($0)
                    return CGSize(width: size.width * scale, height: size.height * scale)
                }
                if labels.showScale || isTight && scale <= least { return (labels, scale) }
            }
            scale = max(least, scale * 0.85)
        }
    }

    /// The labels of `projection`'s window, each as large as `measure` says
    /// its text is, with `name` at an end of the horizontal axis. Where they are
    /// `isTight` the marks can be as near each other as leaves them apart.
    ///
    /// A label whose place `isUnder` a dot is across its axis instead, and there is
    /// none where that is no better.
    init(
        _ projection: Projection, name: String? = nil, isTight: Bool = false,
        isUnder: (CGRect) -> Bool = { _ in false }, measure: (String) -> CGSize
    ) {
        let (window, size) = (projection.window, projection.size)
        let line = measure("0").height
        let spacing = isTight ? line * 1.5 : max(36, line * 2)
        let across = AxisSteps(over: window.across, length: size.width, spacing: spacing) {
            measure($0.text).width + Self.gap * 3
        }
        let upward = AxisSteps(over: window.upward, length: size.height, spacing: spacing) { _ in 0 }
        let widest = across.marks.map { measure($0.label.text).width }.max() ?? 0
        showScale =
            Self.hasTwo(across.marks.map { projection.across($0.value) * size.width }, in: size.width - widest)
            && Self.hasTwo(upward.marks.map { projection.down($0.value) * size.height }, in: size.height - line)
        isBare = !upward.marks.contains {
            $0.value != 0 && Self.isWhole(line, at: projection.down($0.value) * size.height, in: size.height)
        }
        let axis = CGPoint(x: projection.across(0) * size.width, y: projection.down(0) * size.height)
        verticalAxis = window.across.contains(0) ? axis.x : nil
        horizontalAxis = window.upward.contains(0) ? axis.y : nil

        /// How far down a label `height` tall can be: beneath the axis, then above it.
        func tops(_ height: CGFloat) -> [CGFloat] {
            let below = Self.held(axis.y + Self.clearance.down, to: size.height - height - Self.gap)
            let above = min(axis.y - Self.clearance.down, below - Self.gap) - height
            return [below, above >= Self.gap ? above : below + height + Self.gap]
        }
        /// How far across one `width` wide can be: left of the axis, then right of it.
        func lefts(_ width: CGFloat) -> [CGFloat] {
            let left = Self.held(axis.x - Self.clearance.across - width, to: size.width - width - Self.gap)
            let right = max(axis.x + Self.clearance.across, left + width + Self.gap)
            return [left, right + width + Self.gap <= size.width ? right : left - width - Self.gap]
        }

        if let name {
            let own = measure(name)
            // Past the axis from its numbers, and away from the y axis's.
            let left = axis.x > size.width * 3 / 4 ? Self.gap : size.width - own.width - Self.gap
            add(name, tops(own.height).reversed().map { CGPoint(x: left, y: $0) }, own, in: size, isUnder)
        }
        for mark in across.marks {
            let place = projection.across(mark.value) * size.width
            columns.append(place)
            let text = mark.label.text
            let own = measure(text)
            let tops = tops(own.height)
            // 0 goes to the left of the y axis, which would cross it.
            let lefts = mark.value == 0 ? lefts(own.width) : [place - own.width / 2]
            add(text, tops.flatMap { top in lefts.map { CGPoint(x: $0, y: top) } }, own, in: size, isUnder)
        }
        for mark in upward.marks {
            let place = projection.down(mark.value) * size.height
            rows.append(place)
            // The one 0 beside the origin serves both axes.
            if mark.value == 0, verticalAxis != nil { continue }
            let text = mark.label.text
            let own = measure(text)
            let places = lefts(own.width).map { CGPoint(x: $0, y: place - own.height / 2) }
            add(text, places, own, in: size, isUnder)
        }
    }

    /// Whether what is `length` long and has its middle at `place` is within `whole`.
    private static func isWhole(_ length: CGFloat, at place: CGFloat, in whole: CGFloat) -> Bool {
        place >= length / 2 && place <= whole - length / 2
    }

    /// Whether two of `places`, which are evenly apart, are in any `length` along
    /// them.
    private static func hasTwo(_ places: [Double], in length: Double) -> Bool {
        places.count > 1 && abs(places[1] - places[0]) * 2 <= length
    }

    /// Kept `gap` from the near edge and no further than `furthest`.
    private static func held(_ place: CGFloat, to furthest: CGFloat) -> CGFloat {
        max(gap, min(place, furthest))
    }

    /// Adds a label at the first of `places` where no dot is over it, if it is on the
    /// screen there and over no other.
    private mutating func add(
        _ text: String, _ places: [CGPoint], _ own: CGSize, in size: CGSize, _ isUnder: (CGRect) -> Bool
    ) {
        let frames = places.map { CGRect(origin: $0, size: own) }
        guard let frame = frames.first(where: { !isUnder($0) }), CGRect(origin: .zero, size: size).contains(frame),
            !labels.contains(where: { $0.frame.insetBy(dx: -2, dy: 0).intersects(frame) })
        else { return }
        labels.append(Label(text: text, frame: frame))
    }
}
