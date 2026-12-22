/// Finds where a curve breaks, from samples alone. No number of samples
/// proves a break, so each place where there may be one is looked at closer
/// and closer: a round divides it into parts, and keeps the part where the
/// change is. What the change does as the place narrows tells the two apart.
/// The change across a steep but continuous piece, as of e^(20x) or
/// atan(1000x), shrinks with it; the change across a jump holds, and that
/// across a pole grows.
///
/// It looks at three kinds of place (`Suspect.Kind`), and divides one until
/// it is 2⁻²⁴ of the first points' step, `maximumRounds` rounds have passed,
/// or its points run out. It is a break if the change held while the place
/// became `Suspect.fullProof` times narrower, or `Suspect.proof` times and
/// the curve came up to it without turning back (`Approach`); a curve that is
/// a wave too fast for the first points needs the first of these (`isWave`).
/// It is one too if the change grew by `Suspect.proof` times, as no jump's
/// or wave's does. Otherwise it is joined.
///
/// So a continuous curve that rises by as much within 2⁻²⁴ of a step, or
/// within a 32nd of one when there are too many places to search each that
/// far, is taken to break there, and where there are too many to search even
/// so far, each is joined.
struct BreakSearch {
    static let maximumRounds = 9

    /// The breaks, each by the samples on its two sides.
    private var gaps: [(left: Double, right: Double)] = []
    private let scale: SampleScale
    private let finest: Double
    private let proof: Double
    private var suspects: [Suspect]
    private var rounds = 0
    private var parts = 2

    /// The left side of each break: the curve is not joined from it to the next
    /// sample.
    var breaks: Set<Double> {
        Set(gaps.map(\.left))
    }

    /// The `samples` without those inside a break. Two places may
    /// close in on one break, and leave samples between its two sides.
    func outsideBreaks(_ samples: [Sample]) -> [Sample] {
        guard !gaps.isEmpty else { return samples }
        var outside: [Sample] = []
        var gaps = gaps.sorted { $0.left < $1.left }[...]
        var end = -Double.infinity
        for sample in samples.sorted(by: { $0.across < $1.across }) {
            while let gap = gaps.first, gap.left < sample.across {
                end = max(end, gap.right)
                gaps.removeFirst()
            }
            if sample.across >= end { outside.append(sample) }
        }
        return outside
    }

    init(_ samples: [Sample], scale: SampleScale) {
        self.scale = scale
        finest = Curve.step(in: scale.window) / 16_777_216
        proof = Self.isWave(samples) ? Suspect.fullProof : Suspect.proof
        suspects = Suspect.among(samples, scale: scale)
    }

    /// Whether more than half the samples are above both neighbours or below
    /// both: the curve is a wave faster than they can follow, and any two of
    /// them may look like a jump.
    private static func isWave(_ samples: [Sample]) -> Bool {
        let heights = samples.compactMap(\.height)
        let rising = zip(heights, heights.dropFirst()).filter { $0 != $1 }.map { $0 < $1 }
        return zip(rising, rising.dropFirst()).count { $0 != $1 } * 2 > samples.count
    }

    /// The points of the next round, at most `budget`; `nil` once every
    /// place is settled. A round takes at most a third of what is left if
    /// it can, so many places are each divided into fewer parts for more
    /// rounds.
    mutating func next(within budget: Int) -> [Double]? {
        func cost(_ parts: Int) -> Int { suspects.reduce(0) { $0 + $1.parts(of: parts) - 1 } }
        guard !suspects.isEmpty, rounds < Self.maximumRounds, cost(2) <= budget else {
            for suspect in suspects { settle(suspect) }
            suspects = []
            return nil
        }
        rounds += 1
        parts = [8, 4].first { cost($0) <= budget / 3 } ?? 2
        return suspects.flatMap { suspect in
            let count = suspect.parts(of: parts)
            return (1..<count).map { part in
                suspect.left.across + (suspect.right.across - suspect.left.across) * Double(part) / Double(count)
            }
        }
    }

    /// Takes the round's samples in, in the order `next` asked for them.
    mutating func take(_ found: [Sample]) {
        var narrowed: [Suspect] = []
        var start = 0
        for suspect in suspects {
            let end = start + suspect.parts(of: parts) - 1
            for next in suspect.narrowed(to: [suspect.left] + found[start..<end] + [suspect.right], scale: scale) {
                if isFinest(next) { settle(next) } else { narrowed.append(next) }
            }
            start = end
        }
        suspects = narrowed
    }

    /// Whether a place is as narrow as it is to be, or as its doubles let it
    /// be.
    private func isFinest(_ suspect: Suspect) -> Bool {
        let ulp = max(abs(suspect.left.across), abs(suspect.right.across)).ulp
        return suspect.right.across - suspect.left.across <= max(finest, ulp * 16)
    }

    private mutating func settle(_ suspect: Suspect) {
        gaps += suspect.gaps(scale: scale, needing: proof)
    }
}
