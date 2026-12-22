import EngineInterface

/// Gives the height of a curve at each x it is asked for, in order: a
/// number, or `nil` where the function has no real value, which is wherever
/// any part of it is imaginary, as √x is at −4 and so (√x)² is too. A value
/// that is not finite is read as none. It gives the same heights for the same
/// points, and throws when it cannot sample the function or is stopped.
public typealias PointSampler = @Sendable ([Double]) async throws(EngineError) -> [Double?]

extension Curve {
    /// The most points one curve asks its sampler for in one window, and the
    /// most calls it makes.
    public static let maximumPoints = 2_000
    public static let maximumCalls = 1 + BreakSearch.maximumRounds + BendRefinement.maximumRounds

    /// The curve of the function `sampler` gives the heights of, in
    /// `window`. The same function in the same window gives the same curve.
    ///
    /// It is sampled across the window first (`firstPoints`). Then each place
    /// where it may break is searched (`BreakSearch`), and points are added
    /// where it bends (`BendRefinement`), each call of the sampler asking for
    /// all the points of one round. A run ends where the function has no
    /// value and at each break found.
    ///
    /// All it knows of the function is its samples. What lies whole between
    /// two of the first ones, as a narrow spike may, is not seen, nor is a
    /// hole at one point unless that point is sampled. A jump less than about
    /// two and a half times the curve's own change over a step may be joined,
    /// by a piece as steep as the step is narrow. So may jumps and poles too
    /// many to search for, as a tangent's are in most windows 320 across, and,
    /// with both sides up, poles gentler than 1/|x| and one within a step of
    /// the window's edge. So may two poles closer than about two steps, and a
    /// pole so weak that it stands out from the curve about it only within a
    /// step. A continuous curve too steep to tell from a jump, as the 21st
    /// root of x at 0, may be parted, and by chance so may a wave far too fast
    /// for the first points.
    public static func sampled(
        in window: PlotWindow, by sampler: PointSampler
    ) async throws(EngineError) -> Curve {
        let scale = SampleScale(window: window)
        var samples = try await ask(sampler, at: firstPoints(in: window))
        var search = BreakSearch(samples, scale: scale)
        while let points = search.next(within: maximumPoints - BendRefinement.reserve - samples.count) {
            let found = try await ask(sampler, at: points)
            search.take(found)
            samples += found
        }
        var asked = samples.count
        samples = search.outsideBreaks(samples)
        let breaks = search.breaks
        var runs = Self.runs(of: samples, breaks: breaks)
        var bends = BendRefinement(scale: scale)
        while let points = bends.next(for: runs, within: maximumPoints - asked) {
            let found = try await ask(sampler, at: points)
            asked += found.count
            samples += found
            runs = Self.runs(of: samples, breaks: breaks)
        }
        return Curve(runs: runs)
    }

    /// Both ends of the window, and between them a point for every multiple
    /// of a power of two, 256 to 512 of them. The even multiples are sampled
    /// themselves, so they stay where they are as the window pans, and 0 is
    /// one. The odd ones are each moved by up to a quarter of a step: points
    /// at even steps would see a fast wave, such as sin 200x, as a slow one
    /// of the same height. How far depends only on which multiple it is.
    static func firstPoints(in window: PlotWindow) -> [Double] {
        let (lower, upper) = (window.across.lowerBound, window.across.upperBound)
        let step = Self.step(in: window)
        var points = [lower]
        var count = (lower / step).rounded(.down)
        while count * step < upper {
            let point = (count + offset(of: count)) * step
            if point > lower, point < upper { points.append(point) }
            count += 1
        }
        return points + [upper]
    }

    /// How far the multiple `count` is moved, in steps: an odd one's bits,
    /// mixed by a multiplication, as a fraction from -1/4 to 1/4.
    private static func offset(of count: Double) -> Double {
        let whole = Int64(count)
        guard !whole.isMultiple(of: 2) else { return 0 }
        let mixed = UInt64(bitPattern: whole) &* 0x9E37_79B9_7F4A_7C15
        return Double(mixed >> 40) / 0x1p25 - 0.25
    }

    /// The distance between the first points.
    static func step(in window: PlotWindow) -> Double {
        let width = window.across.upperBound - window.across.lowerBound
        return Double(sign: .plus, exponent: (width / 256).exponent, significand: 1)
    }

    /// One call of the sampler, not made once the task is cancelled.
    private static func ask(_ sampler: PointSampler, at points: [Double]) async throws(EngineError) -> [Sample] {
        guard !Task.isCancelled else { throw .cancelled }
        let heights = try await sampler(points)
        guard heights.count == points.count else { throw .failed(.couldNotDoThis) }
        return zip(points, heights).map { point, height in
            Sample(across: point, height: height.flatMap { $0.isFinite ? $0 : nil })
        }
    }

    /// The samples as runs, parted where there is no value and after each
    /// `breaks`. A point alone, with no value on either side of it, is not
    /// drawn: which of them are seen depends on the points sampled.
    static func runs(of samples: [Sample], breaks: Set<Double>) -> [[Point]] {
        var runs: [[Point]] = []
        var run: [Point] = []
        func end() {
            if run.count > 1 { runs.append(run) }
            run = []
        }
        for sample in samples.sorted(by: { $0.across < $1.across }) {
            guard let height = sample.height else {
                end()
                continue
            }
            if run.last?.across != sample.across { run.append(Point(across: sample.across, height: height)) }
            if breaks.contains(sample.across) { end() }
        }
        end()
        return runs
    }
}
