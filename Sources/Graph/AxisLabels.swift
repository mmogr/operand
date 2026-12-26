import Plotting
import SwiftUI

/// The grid's lines and where its labels go, in points. Labels are beside
/// their axis, or along the nearest edge when the axis is off the screen.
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

    private static let gap = 4.0

    /// The labels of `projection`'s window in text at the reader's size, which is
    /// `growth` times the usual one and as large as `measure` says, and how much
    /// smaller than that they are, 1 where they are not. A line of them is no
    /// more than an eighth of the view, so a number beside the origin leaves the
    /// curves there to be seen, and they are smaller again where that is what it
    /// takes for each axis to show its scale. They are never smaller than at the
    /// usual text size, at which they are as they are.
    static func fitting(
        _ projection: Projection, name: String? = nil, growth: Double, measure: (String) -> CGSize
    ) -> (labels: Self, scale: Double) {
        let least = 1 / growth
        guard least < 1 else { return (Self(projection, name: name, measure: measure), 1) }
        var scale = min(1, max(least, min(projection.size.width, projection.size.height) / 8 / measure("0").height))
        while true {
            for isTight in [false, true] {
                let labels = Self(projection, name: name, isTight: isTight) {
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
    init(_ projection: Projection, name: String? = nil, isTight: Bool = false, measure: (String) -> CGSize) {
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
        let axis = CGPoint(x: projection.across(0) * size.width, y: projection.down(0) * size.height)
        verticalAxis = window.across.contains(0) ? axis.x : nil
        horizontalAxis = window.upward.contains(0) ? axis.y : nil

        if let name {
            let own = measure(name)
            // Past the axis from its numbers, and away from the y axis's.
            let numbers = Self.held(axis.y + Self.gap, to: size.height - own.height - Self.gap)
            let above = numbers - own.height - Self.gap
            let left = axis.x > size.width * 3 / 4 ? Self.gap : size.width - own.width - Self.gap
            let top = above >= Self.gap ? above : numbers + own.height + Self.gap
            add(name, CGRect(origin: CGPoint(x: left, y: top), size: own), in: size)
        }
        for mark in across.marks {
            let place = projection.across(mark.value) * size.width
            columns.append(place)
            let text = mark.label.text
            let own = measure(text)
            // 0 goes to the left of the y axis, which would cross it.
            let left = mark.value == 0 ? place - Self.gap - own.width : place - own.width / 2
            let top = Self.held(axis.y + Self.gap, to: size.height - own.height - Self.gap)
            add(text, CGRect(origin: CGPoint(x: left, y: top), size: own), in: size)
        }
        for mark in upward.marks {
            let place = projection.down(mark.value) * size.height
            rows.append(place)
            // The one 0 beside the origin serves both axes.
            if mark.value == 0, verticalAxis != nil { continue }
            let text = mark.label.text
            let own = measure(text)
            let left = Self.held(axis.x - Self.gap - own.width, to: size.width - own.width - Self.gap)
            add(text, CGRect(origin: CGPoint(x: left, y: place - own.height / 2), size: own), in: size)
        }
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

    private mutating func add(_ text: String, _ frame: CGRect, in size: CGSize) {
        guard CGRect(origin: .zero, size: size).contains(frame),
            !labels.contains(where: { $0.frame.insetBy(dx: -2, dy: 0).intersects(frame) })
        else { return }
        labels.append(Label(text: text, frame: frame))
    }
}
