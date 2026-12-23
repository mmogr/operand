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

    private static let gap = 4.0

    /// The labels of `projection`'s window, each as large as `measure` says
    /// its text is, with `name` at an end of the horizontal axis.
    init(_ projection: Projection, name: String? = nil, measure: (String) -> CGSize) {
        let (window, size) = (projection.window, projection.size)
        let line = measure("0").height
        let across = AxisSteps(over: window.across, length: size.width, spacing: max(36, line * 2)) {
            measure($0.text).width + Self.gap * 3
        }
        let upward = AxisSteps(over: window.upward, length: size.height, spacing: max(36, line * 2)) { _ in 0 }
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
