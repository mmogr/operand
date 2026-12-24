import SwiftUI

/// Which of the graph's marked places have a dot, and what a tap does to them.
extension GraphModel {
    /// How near one another two dots may be, middle to middle, in points: a
    /// dot's width, and enough of a gap to tell two from one. It is a choice.
    static let dotSpacing: CGFloat = 18
    /// How near one another two are drawn that look like one, in points.
    static let sameSpot: CGFloat = 0.5

    /// The places that have a dot: the one selected, and each from left to
    /// right that is clear of it and of those before. Those outside the window
    /// are among them, so none comes or goes as a drag brings others in.
    var dots: [MarkedPlace] { spots.map { $0.places[0] } }

    /// Each dot's place, and after it those drawn at the very same spot, from
    /// left to right. They are not shown to be one, and one dot stands for all.
    var spots: [(places: [MarkedPlace], middle: CGPoint)] {
        // Read before the size, which is not observed, so that a view that asks
        // too soon is told of the points when they come.
        let (places, chosen) = (places, selectedPlace)
        guard size != nil else { return [] }
        var held = chosen.flatMap { dot in place(of: dot.point).map { (places: [dot], middle: $0) } }
        var kept: [(places: [MarkedPlace], middle: CGPoint)] = []
        for one in places where one.id != chosen?.id {
            guard let place = place(of: one.point) else { continue }
            if let middle = held?.middle, Self.distance(middle, place) < Self.dotSpacing {
                if Self.distance(middle, place) <= Self.sameSpot { held?.places.append(one) }
                continue
            }
            // They are in order across, so only the last few can be near.
            let near = kept.indices.reversed().prefix { place.x - kept[$0].middle.x < Self.dotSpacing }
                .filter { Self.distance(kept[$0].middle, place) < Self.dotSpacing }
            if near.isEmpty {
                kept.append(([one], place))
            } else if let same = near.first(where: { Self.distance(kept[$0].middle, place) <= Self.sameSpot }) {
                kept[same].places.append(one)
            }
        }
        return kept + [held].compactMap(\.self)
    }

    private static func distance(_ one: CGPoint, _ other: CGPoint) -> CGFloat {
        hypot(one.x - other.x, one.y - other.y)
    }

    /// A tap at `place`: selects what is at the dot that is nearest, if one is
    /// near enough to be touched, and otherwise none. On the dot selected it
    /// selects the next place at that very spot, if there is one.
    func tap(at place: CGPoint) {
        guard let dot = dot(near: place, within: Self.grasp, among: dots) else { return clearSelection() }
        guard dot == selectedPlace else { return select(dot.id) }
        // The next after it in their order, so that taps go round them all.
        let here = Set(spots.last?.places ?? [])
        guard here.count > 1, let index = places.firstIndex(of: dot) else { return }
        let after = (places[(index + 1)...] + places[..<index]).first(where: here.contains)
        if let after { select(after.id) }
    }

    /// The place whose dot the point of a trace is near enough to be on: one of
    /// its own curve.
    func dot(under trace: Trace) -> MarkedPlace? {
        place(of: trace).flatMap { place in
            dot(near: place, within: Self.snap, among: dots.filter { $0.curves.contains(trace.curve.id) })
        }
    }

    private func dot(near place: CGPoint, within reach: CGFloat, among dots: [MarkedPlace]) -> MarkedPlace? {
        point(near: place, within: reach, among: dots.map(\.point)).flatMap { near in dots.first { $0.point == near } }
    }
}
