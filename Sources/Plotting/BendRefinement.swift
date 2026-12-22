/// Adds points where a curve bends, so that its straight pieces look like
/// it: where a point stands off the line through its neighbours by more than
/// `tolerance` of the window, the piece on each side of it is halved, the
/// furthest off first, for `maximumRounds` rounds.
struct BendRefinement {
    static let maximumRounds = 3
    /// The points kept for it out of `Curve.maximumPoints`; it has what the
    /// search for breaks leaves as well.
    static let reserve = 500
    /// About a pixel of a graph a thousand high.
    static let tolerance = 0.001

    let scale: SampleScale
    private var rounds = 0

    init(scale: SampleScale) {
        self.scale = scale
    }

    /// The next round's points, at most `budget`; `nil` once there are none
    /// to add.
    mutating func next(for runs: [[Curve.Point]], within budget: Int) -> [Double]? {
        guard rounds < Self.maximumRounds, budget > 0 else { return nil }
        rounds += 1
        var bends: [(offset: Double, middle: Double)] = []
        for run in runs where run.count > 2 {
            let offsets = [0] + run.indices.dropFirst().dropLast().map { offset(run, $0) } + [0]
            for index in run.indices.dropLast() {
                let offset = max(offsets[index], offsets[index + 1])
                let middle = run[index].across + (run[index + 1].across - run[index].across) / 2
                if offset > Self.tolerance, middle > run[index].across, middle < run[index + 1].across {
                    bends.append((offset, middle))
                }
            }
        }
        guard !bends.isEmpty else { return nil }
        bends.sort { ($0.offset, $1.middle) > ($1.offset, $0.middle) }
        return bends.prefix(budget).map(\.middle)
    }

    /// How far the point at `index` is seen to stand from the line through
    /// its neighbours.
    private func offset(_ run: [Curve.Point], _ index: Int) -> Double {
        let (left, right) = (run[index - 1], run[index + 1])
        let across = scale.across(right.across - left.across)
        let rise = scale.height(right.height) - scale.height(left.height)
        let along = scale.across(run[index].across - left.across)
        let height = scale.height(run[index].height) - scale.height(left.height)
        return abs(height * across - rise * along) / (across * across + rise * rise).squareRoot()
    }
}
