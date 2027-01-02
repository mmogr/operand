import Plotting
import SwiftUI

/// The window a graph opens on, which a double tap shows again: x from −10 to 10,
/// and as much of y as the view's shape gives with units as long up as across. 0 is
/// in the middle, unless higher or lower holds more of the points near it that are
/// marked, and a low view shows up to twice as much for all of them to be in it. Where a
/// crossing of a system's rows is still outside, 0 is in the middle and it shows as much
/// as has every one of them in it.
extension GraphModel {
    /// Whether the window is the starting one.
    enum Start: Equatable {
        /// It is, for no curve yet: it is found once each has been sampled.
        case opening
        case shown(CGSize)
        /// It was moved or scaled.
        case left

        /// Whether one is to be found again for a view of the size `size`, which is
        /// wider or narrower than the one it was found for, or higher or lower by a
        /// fifth, as when a phone is opened. A row of a slider that comes or goes is
        /// less, and the window is not to move about as one is dragged.
        func isWorn(in size: CGSize) -> Bool {
            guard case .shown(let old) = self else { return false }
            return size.width != old.width || abs(size.height - old.height) > old.height / 5
        }
    }

    /// Ten each way from the origin, which a view's shape then makes taller
    /// or shorter.
    static let square: PlotWindow = {
        guard let window = PlotWindow(across: -10...10, upward: -10...10) else {
            preconditionFailure("The window ten each way is one")
        }
        return window
    }()

    /// How far from the edge a point is to be held, in points: its dot is whole.
    static let startingMargin = 14.0
    /// How far above the lower edge one is, or the horizontal axis, in a window that
    /// is not about 0, in points: the axis's numbers are beneath it.
    static let startingRoomForNumbers = 30.0

    /// `window`, of a view of the size `old`, as one of the size `size` shows it.
    static func fitted(_ window: PlotWindow, from old: CGSize, to size: CGSize) -> PlotWindow {
        let middle = Projection(window: window, size: size).place(at: CGPoint(x: size.width / 2, y: size.height / 2))
        return window.zoomed(
            across: 1, upward: old.height / old.width * (size.width / size.height), about: middle)
    }

    /// How many times as much it can show, both ways, for all of those points to be
    /// in it: the least of these that is enough, and 1 where none is.
    static let startingScales = [1, 1.25, 1.5, 1.75, 2]

    /// The starting window of a view of the size `size` that shows `curves`, and systems
    /// whose rows cross at `crossings`.
    static func starting(for curves: [Curve], crossing crossings: [Curve.Point] = [], in size: CGSize) -> PlotWindow {
        let window = holding(pointsNearTheMiddle(of: curves) + crossings.map(\.height), in: size)
        let edges = CGRect(origin: .zero, size: size).insetBy(dx: startingMargin, dy: startingMargin)
        let shown = Projection(window: window, size: size)
        let isInIt = crossings.allSatisfy { edges.contains(shown.place(of: $0)) }
        guard !isInIt, !edges.isEmpty else { return window }
        // As far from the middle as each is, over how far it may be, in quarters.
        let square = Projection(window: fitted(square, from: CGSize(width: 1, height: 1), to: size), size: size)
        let scale = crossings.reduce(1) { scale, point in
            let place = square.place(of: point)
            let (across, down) = (abs(place.x - edges.midX), abs(place.y - edges.midY))
            return max(scale, across / (edges.width / 2), down / (edges.height / 2))
        }
        let shows = (scale * 4).rounded(.up) / 4
        return square.window.zoomed(across: 1 / shows, upward: 1 / shows, about: .init(across: 0, height: 0))
    }

    /// The window that holds the most of the points at `heights`.
    private static func holding(_ heights: [Double], in size: CGSize) -> PlotWindow {
        let square = fitted(square, from: CGSize(width: 1, height: 1), to: size)
        let heights = heights.sorted()
        guard let lowest = heights.first, let highest = heights.last else { return square }
        // How far a point of the view is, in units of y, as it is and scaled.
        let least = (square.across.upperBound - square.across.lowerBound) / size.width
        let (half, room) = (size.height / 2 - startingMargin, size.height - startingMargin - startingRoomForNumbers)
        guard max(-lowest, highest) > half * least else { return square }
        let scale = startingScales.first { highest - lowest <= room * least * $0 } ?? 1
        let unit = least * scale
        let window = square.zoomed(across: 1 / scale, upward: 1 / scale, about: .init(across: 0, height: 0))
        let held = heights.count { abs($0) <= half * unit }
        guard room > 0, var span = fullest(heights, room: room * unit), heights.count(where: span.contains) > held
        else { return window }
        // With the axis, where there is room for it too.
        let axis = min(span.lowerBound, 0)...max(span.upperBound, 0)
        if axis.upperBound - axis.lowerBound <= room * unit { span = axis }
        // To the nearest quarter, so that samples a little apart give one window.
        let below = (startingRoomForNumbers - startingMargin) * unit
        let middle = ((span.lowerBound + span.upperBound - below) * 2).rounded() / 4
        return window.panned(across: 0, upward: middle)
    }

    /// The span no longer than `room` with the most of `heights`, which are in order,
    /// and of those with as many the nearest 0.
    private static func fullest(_ heights: [Double], room: Double) -> ClosedRange<Double>? {
        var best: (span: ClosedRange<Double>, count: Int)?
        var first = 0
        for (last, height) in heights.enumerated() {
            while height - heights[first] > room { first += 1 }
            let (span, count) = (heights[first]...height, last - first + 1)
            let isNearer = best.map { abs(span.lowerBound + height) < abs($0.span.lowerBound + $0.span.upperBound) }
            if count > best?.count ?? 0 || count == best?.count && isNearer == true { best = (span, count) }
        }
        return best?.span
    }

    /// The heights of what is marked on `curves` in the middle half of the starting
    /// window's width, as their samples show it: where each crosses the horizontal
    /// axis or turns, and where two meet.
    private static func pointsNearTheMiddle(of curves: [Curve]) -> [Double] {
        let places = (-100...100).map { Double($0) / 20 }
        let sampled = curves.prefix(GraphMarker.mostCurvesMet).map { curve in places.map(curve.reading) }
        var heights: [Double] = []
        for (index, readings) in sampled.enumerated() {
            heights += crossings(readings) { _ in 0 }.map { _ in 0 } + turns(readings)
            for others in sampled[(index + 1)...] {
                heights += crossings(readings) { place in
                    others[place].flatMap { other in
                        place > 0 && others[place - 1]?.run != other.run ? nil : other.height
                    }
                }
            }
        }
        return heights
    }

    /// The heights at which `readings` pass from one side of `other` to the other
    /// within a run.
    private static func crossings(_ readings: [Curve.Reading?], of other: (Int) -> Double?) -> [Double] {
        var found: [Double] = []
        var last: (run: Int, isAbove: Bool)?
        for (place, reading) in readings.enumerated() {
            guard let reading, let level = other(place) else {
                last = nil
                continue
            }
            if last?.run != reading.run { last = nil }
            guard !Curve.isLevel(reading.height, level) else { continue }
            let isAbove = reading.height > level
            if let last, last.isAbove != isAbove { found.append(reading.height) }
            last = (reading.run, isAbove)
        }
        return found
    }

    /// The heights at which `readings` turn within a run.
    private static func turns(_ readings: [Curve.Reading?]) -> [Double] {
        var found: [Double] = []
        var rises: Bool?
        for (before, now) in zip(readings, readings.dropFirst()) {
            guard let before, let now, before.run == now.run else {
                rises = nil
                continue
            }
            guard !Curve.isLevel(now.height, before.height) else { continue }
            let goesUp = now.height > before.height
            if let rises, rises != goesUp { found.append(before.height) }
            rises = goesUp
        }
        return found
    }
}

extension Curve {
    /// The height a curve is drawn at somewhere, and which of its runs that is on.
    struct Reading {
        let run: Int
        let height: Double
    }

    /// Whether two heights read between samples are one but for how they are rounded.
    fileprivate static func isLevel(_ one: Double, _ other: Double) -> Bool {
        abs(one - other) <= 1e-9 * max(1, abs(one))
    }

    fileprivate func reading(at across: Double) -> Reading? {
        guard let run = runs.firstIndex(where: { $0[0].across <= across && across <= $0[$0.count - 1].across }) else {
            return nil
        }
        return height(at: across).map { Reading(run: run, height: $0) }
    }
}
