/// A place where a curve may break, between two samples, and what is known
/// of it so far. What tells a break from a steep piece is how the change
/// across the place goes as it narrows, and that is taken in the curve's own
/// units: the window's height decides only what is too small to be seen.
struct Suspect {
    enum Kind {
        /// One end has a value and the other has none: the place holds an
        /// end of the function's domain, and is narrowed to it.
        case edge
        /// The curve moves across the place against how it goes on both sides
        /// of it, or by much more: a pole it changes sign across, a jump, or
        /// a steep piece.
        case jump
        /// A sample above both its neighbours, or below both, that the curve
        /// comes to faster and faster: a pole it does not change sign across,
        /// as 1/x² has, or a hump.
        case peak(Sample)
    }

    let kind: Kind
    let left: Sample
    let right: Sample
    /// The change across the place, up or down, and for a peak from its top
    /// to the lower of its neighbours.
    let change: Double
    /// The change across the place, and its width, when it was first seen.
    private var firstChange: Double
    private var firstWidth: Double
    /// How many times narrower the place has become while it went on looking
    /// like a break.
    private var held = 1.0
    private var approach = Approach(from: [], to: [])
    /// For an edge, whether the sample with a value has none beside it.
    private var isAlone = false

    /// The least change worth a look, about four pixels of a graph a
    /// thousand high.
    private static let least = 1.0 / 256
    /// Less than this much of the change left, and the place is only steep:
    /// an even slope keeps an eighth of its change when it is cut in eight.
    private static let kept = 0.45
    /// At least this much of the change left, and it is taken to hold.
    private static let steady = 0.9
    /// The change across a pole grows without end, and that across a jump
    /// does not. One that has grown by this much is no jump, and by
    /// `proof` times no wave or hump either.
    private static let growth = 4.0
    /// How many times narrower a place must become, still looking like a
    /// break, to be one.
    static let proof = 32.0
    /// How many times narrower is proof enough whatever the curve does
    /// beside the place.
    static let fullProof = 4_096.0

    private init(_ kind: Kind, from left: Sample, to right: Sample, change: Double) {
        self.kind = kind
        self.left = left
        self.right = right
        self.change = change
        firstChange = change
        firstWidth = right.across - left.across
    }

    /// The least change it may have left to be searched on. Halving a steep
    /// piece keeps half its change each time, so the first counts as well.
    private var leastKept: Double {
        Self.kept * max(abs(change), abs(firstChange))
    }

    private var isReversed: Bool {
        approach.isReversed(by: change)
    }

    private var width: Double {
        right.across - left.across
    }

    /// The place `next` that this one is narrowed to, with what is known.
    private func followed(by next: Self, approach: Approach, isLikeBreak: Bool) -> Self {
        var next = next
        next.firstChange = firstChange
        next.firstWidth = firstWidth
        next.held = isLikeBreak ? held * width / next.width : 1
        next.approach = approach
        return next
    }
}

// MARK: - Among the first samples

extension Suspect {
    /// The places among the first samples, in order.
    static func among(_ samples: [Sample], scale: SampleScale) -> [Self] {
        let changes = zip(samples, samples.dropFirst()).map(change)
        var found = changes.indices.compactMap { edge(at: $0, among: samples) }
        let jumps = changes.indices.compactMap { index in
            jump(at: index, among: samples, changes, scale: scale).map { (index: index, place: $0) }
        }
        // Beside a piece nearly as large the pole may be in either, and it is
        // looked for about the sample between them.
        let reversed = Set(
            jumps.filter { jump in
                jump.place.isReversed
                    && greatestBeside(jump.index, in: changes) < Self.steady * abs(jump.place.change)
            }.map(\.index))
        // The piece up to the top of a pole such as 1/x² has stands out as a
        // jump does, but the pole is about the top.
        var peaked: Set<Int> = []
        for index in changes.indices.dropFirst() where reversed.isDisjoint(with: [index - 1, index]) {
            guard let peak = peak(at: index, among: samples, changes, scale: scale) else { continue }
            found.append(peak)
            peaked.formUnion([index - 1, index])
        }
        found += jumps.filter { reversed.contains($0.index) || !peaked.contains($0.index) }.map(\.place)
        return found.sorted { $0.left.across < $1.left.across }
    }

    private static func change(_ left: Sample, _ right: Sample) -> Double? {
        guard let before = left.height, let after = right.height else { return nil }
        return after - before
    }

    private static func edge(at index: Int, among samples: [Sample]) -> Self? {
        let (left, right) = (samples[index], samples[index + 1])
        guard (left.height == nil) != (right.height == nil) else { return nil }
        let further = left.height == nil ? index + 2 : index - 1
        var edge = Self(.edge, from: left, to: right, change: 0)
        edge.isAlone = samples.indices.contains(further) && samples[further].height == nil
        return edge
    }

    /// The place from the sample at `index` to the next, if the curve moves
    /// across it against how it goes on both sides and by more, or by twice
    /// as much as on either side.
    private static func jump(
        at index: Int, among samples: [Sample], _ changes: [Double?], scale: SampleScale
    ) -> Self? {
        guard let change = changes[index] else { return nil }
        let across = scale.change(samples[index], samples[index + 1])
        guard across > least else { return nil }
        let before = index > 0 ? scale.change(samples[index - 1], samples[index]) : 0
        let after = index + 2 < samples.count ? scale.change(samples[index + 1], samples[index + 2]) : 0
        let standsOut = across >= 2 * max(before, after)
        guard standsOut || greatestBeside(index, in: changes) <= abs(change) else { return nil }
        var place = Self(.jump, from: samples[index], to: samples[index + 1], change: change)
        place.approach = Approach(from: samples[...index].suffix(3), to: samples[(index + 1)...].prefix(3))
        return standsOut || place.isReversed ? place : nil
    }

    /// The greater of the changes on the two sides of the one at `index`.
    private static func greatestBeside(_ index: Int, in changes: [Double?]) -> Double {
        let before = index > 0 ? changes[index - 1] ?? 0 : 0
        let after = index + 1 < changes.count ? changes[index + 1] ?? 0 : 0
        return max(abs(before), abs(after))
    }

    /// The place about the sample at `index`, if that is a peak the curve
    /// comes to faster and faster on its lower side.
    private static func peak(
        at index: Int, among samples: [Sample], _ changes: [Double?], scale: SampleScale
    ) -> Self? {
        guard var peak = peak(samples[index - 1], samples[index], samples[index + 1], scale: scale) else { return nil }
        // Level on one side, it is a top only if the curve then goes back: the
        // tread of a stair is not.
        let (before, after) = (changes[index - 1] ?? 0, changes[index] ?? 0)
        if before == 0 {
            guard index > 1, (changes[index - 2] ?? 0) * after < 0 else { return nil }
        } else if after == 0 {
            guard index + 1 < changes.count, (changes[index + 1] ?? 0) * before < 0 else { return nil }
        }
        let isLeft = abs(before) >= abs(after)
        let outer = isLeft ? index - 2 : index + 1
        let slower = changes.indices.contains(outer) ? abs(changes[outer] ?? 0) : 0
        guard slower <= peak.change else { return nil }
        peak.approach = Approach(from: samples[..<index].suffix(3), to: samples[(index + 1)...].prefix(3))
        return peak
    }

    /// The place about `middle` if it is above both its neighbours or below
    /// both, by enough to be seen or off the screen.
    private static func peak(_ left: Sample, _ middle: Sample, _ right: Sample, scale: SampleScale) -> Self? {
        guard let before = change(left, middle), let after = change(right, middle), before * after >= 0,
            let top = middle.height
        else { return nil }
        let isSeen = max(scale.change(left, middle), scale.change(middle, right)) > least
        guard isSeen || abs(scale.fromMiddle(top)) > 0.5, before != 0 || after != 0 else { return nil }
        return Self(.peak(middle), from: left, to: right, change: max(abs(before), abs(after)))
    }
}

// MARK: - Narrowing

extension Suspect {
    /// The parts to divide it into in a round that divides places into
    /// `parts`: a peak needs four to become narrower about its top.
    func parts(of parts: Int) -> Int {
        if case .peak = kind { return max(parts, 4) }
        return parts
    }

    /// What is left to search once `samples`, from its left end to its right
    /// at even steps, are known.
    func narrowed(to samples: [Sample], scale: SampleScale) -> [Self] {
        let edges = zip(samples, samples.dropFirst()).filter { ($0.height == nil) != ($1.height == nil) }
            .map { Self(.edge, from: $0, to: $1, change: 0) }
        switch kind {
        case .edge:
            // The edge next to the end that has a value; a value alone at
            // that end has no run to end.
            guard let nearest = left.height == nil ? edges.last : edges.first else { return [] }
            let isStill = left.height == nil ? nearest.right == right : nearest.left == left
            return isAlone && isStill ? [] : [nearest]
        case .jump:
            return edges.isEmpty ? narrowedJump(samples, keeping: leastKept, scale: scale) : edges
        case .peak(let top):
            guard edges.isEmpty else { return edges }
            return narrowedPeak(replacingNearest(to: top, among: samples), scale: scale)
        }
    }

    /// The part the most of the change is seen in, and of those off the screen
    /// the steepest, unless its change shrank as the place did. The part a
    /// break is in keeps all of the change, and goes against the parts beside
    /// it or stands out from the rest.
    private func narrowedJump(_ samples: [Sample], keeping least: Double, scale: SampleScale) -> [Self] {
        let parts = samples.indices.dropLast().map { index in
            (
                index: index, seen: scale.change(samples[index], samples[index + 1]),
                change: Self.change(samples[index], samples[index + 1]) ?? 0
            )
        }
        guard let most = parts.max(by: { ($0.seen, abs($0.change)) < ($1.seen, abs($1.change)) }),
            most.seen > Self.least, abs(most.change) > least
        else { return [] }
        let approach = approach.narrowed(samples, from: most.index, to: most.index + 1)
        let next = parts.filter { $0.index != most.index }.map(\.seen).max() ?? 0
        let isLikeBreak =
            abs(most.change) >= Self.steady * abs(change)
            && (approach.isReversed(by: most.change) || most.seen >= 2 * next)
        let part = Self(.jump, from: samples[most.index], to: samples[most.index + 1], change: most.change)
        return [followed(by: part, approach: approach, isLikeBreak: isLikeBreak)]
    }

    /// The samples with `top`, which is rarely at one of their even steps, in
    /// place of the one nearest to it, if that is not as far out: between two
    /// of them it would have a neighbour too close to stand out from.
    private func replacingNearest(to top: Sample, among samples: [Sample]) -> [Sample] {
        guard let height = top.height, let foot = left.height, let other = right.height,
            let nearest = samples.indices.dropFirst().dropLast().min(by: { first, second in
                abs(samples[first].across - top.across) < abs(samples[second].across - top.across)
            }), let near = samples[nearest].height
        else { return samples }
        var samples = samples
        if height >= max(foot, other) ? height > near : height < near { samples[nearest] = top }
        return samples
    }

    private func narrowedPeak(_ samples: [Sample], scale: SampleScale) -> [Self] {
        guard case .peak(let top) = kind, let height = top.height, let foot = left.height, let other = right.height
        else { return [] }
        let isUp = height >= max(foot, other)
        let inside = samples.indices.dropFirst().dropLast()
        let highest = inside.max { first, second in
            let (first, second) = (samples[first].height ?? 0, samples[second].height ?? 0)
            return isUp ? first < second : first > second
        }
        guard let highest else { return [] }
        // Closer to, the curve may change sign across the place after all.
        for index in [highest - 1, highest] {
            guard let change = Self.change(samples[index], samples[index + 1]) else { continue }
            let approach = approach.narrowed(samples, from: index, to: index + 1)
            guard approach.isReversed(by: change) else { continue }
            let place = Self(.jump, from: samples[index], to: samples[index + 1], change: change)
            return [followed(by: place, approach: approach, isLikeBreak: abs(change) >= Self.steady * self.change)]
        }
        guard let next = Self.peak(samples[highest - 1], samples[highest], samples[highest + 1], scale: scale),
            next.change > leastKept
        else {
            // The top beside a jump may be a turn of the curve near it.
            return narrowedJump(samples, keeping: Self.steady * change, scale: scale)
        }
        let approach = approach.narrowed(samples, from: highest - 1, to: highest + 1)
        return [followed(by: next, approach: approach, isLikeBreak: next.change >= Self.steady * change)]
    }

    /// The two sides of each break the place holds, once it is searched as far
    /// as it is to be. A peak whose top is in the window, or has stopped
    /// growing, is no pole.
    func gaps(scale: SampleScale, needing proof: Double) -> [(left: Double, right: Double)] {
        let grown = abs(change / firstChange)
        let isHeld = held >= Self.fullProof || held >= proof && approach.isDirect(for: change)
        let isGrown = grown >= Self.proof && firstWidth / width >= Self.proof && approach.isDirect(for: change)
        switch kind {
        case .edge:
            return []
        case .jump:
            return isHeld || isGrown && isReversed ? [(left.across, right.across)] : []
        case .peak(let top):
            guard isHeld || isGrown, let height = top.height else { return [] }
            // The pole is on one side of its top or the other, so the top goes
            // with it.
            if grown >= Self.growth { return abs(scale.fromMiddle(height)) > 0.5 ? [(left.across, right.across)] : [] }
            // A top that stays as far above its lower side without growing is
            // at the edge of a jump, which is on that side.
            let isLowerLeft = abs(Self.change(left, top) ?? 0) >= abs(Self.change(top, right) ?? 0)
            return [isLowerLeft ? (left.across, top.across) : (top.across, right.across)]
        }
    }
}
