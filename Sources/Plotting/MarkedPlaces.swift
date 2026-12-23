extension Curve {
    /// The most places one window of a curve is looked in for points to mark.
    static let maximumPlaces = 128
    /// The most steps between samples one place spans.
    private static let longestPlace = 4

    /// Where a point marked on the curve may be, as spans of x in order, none
    /// overlapping: each step across which the samples change sign, the two
    /// either side of a sample higher or lower than both beside it or level
    /// with one, and the first and the last of each run, with as much before
    /// or after it as the first points may have missed, as a curve's end may
    /// be a root. They are only where to look. What is there is for the
    /// engine to prove, and a point the samples show no sign of, as two roots
    /// within one step, is not looked for.
    ///
    /// Only what is in `window` counts: a turning point far above it has no
    /// place. When there are more than `maximumPlaces`, those nearest the
    /// middle are kept, as so many marks could not be told apart.
    func places(in window: PlotWindow) -> [Range<Double>] {
        let gap = Self.step(in: window) * 1.5
        var places: [Range<Double>] = []
        // The gap between two runs is shared at its middle.
        let gaps = zip(runs, runs.dropFirst()).map { left, right in
            Self.middle(left[left.count - 1].across, right[0].across)
        }
        let ends = [window.across.lowerBound] + gaps + [window.across.upperBound.nextUp]
        for (run, (before, after)) in zip(runs, zip(ends, ends.dropFirst())) {
            let (first, last) = (run[0].across, run[run.count - 1].across)
            let edges = [max(before, first - gap)] + run.dropFirst().dropLast().map(\.across) + [min(after, last + gap)]
            places += Self.joined(Self.steps(of: run, in: window), at: edges)
        }
        guard places.count > Self.maximumPlaces else { return places }
        let middle = Self.middle(window.across.lowerBound, window.across.upperBound)
        let nearest = places.sorted { abs($0.lowerBound - middle) < abs($1.lowerBound - middle) }
        return nearest.prefix(Self.maximumPlaces).sorted { $0.lowerBound < $1.lowerBound }
    }

    private static func middle(_ low: Double, _ high: Double) -> Double { low + (high - low) / 2 }

    /// Whether each step from one point of `run` to the next may hold a point
    /// to mark that is in the window.
    private static func steps(of run: [Point], in window: PlotWindow) -> [Bool] {
        let heights = run.map(\.height)
        var steps = zip(heights, heights.dropFirst()).map { $0 == 0 || $1 == 0 || ($0 < 0) != ($1 < 0) }
        steps[0] = true
        steps[steps.count - 1] = true
        for index in heights.indices.dropFirst().dropLast() {
            let (rise, next) = (heights[index] - heights[index - 1], heights[index + 1] - heights[index])
            let turns = rise == 0 || next == 0 ? rise != next : (rise < 0) != (next < 0)
            if turns { (steps[index - 1], steps[index]) = (true, true) }
        }
        for index in steps.indices where steps[index] {
            // The curve may go a little past its samples.
            let around = heights[max(0, index - 1)...min(heights.count - 1, index + 2)]
            let (low, high) = (around.min() ?? 0, around.max() ?? 0)
            steps[index] = low <= window.upward.upperBound && high >= window.upward.lowerBound
        }
        return steps
    }

    /// The steps that are marked `true` as places from one of the `edges` to
    /// another, each as long as the marked steps that run on, but no longer
    /// than `longestPlace`.
    private static func joined(_ steps: [Bool], at edges: [Double]) -> [Range<Double>] {
        var places: [Range<Double>] = []
        var start: Int?
        for index in 0...steps.count {
            let goesOn = index < steps.count && steps[index]
            if let begun = start, !goesOn || index - begun == longestPlace {
                if edges[begun] < edges[index] { places.append(edges[begun]..<edges[index]) }
                start = nil
            }
            if goesOn, start == nil { start = index }
        }
        return places
    }
}
