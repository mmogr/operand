import EngineInterface
import ExpressionCore

extension EngineQueue {
    /// A sampler for one window of the curve `owner`, that gives the engine's
    /// heights of `expression` over `variable`, with every other name in it
    /// the number `values` gives. Make another for each window: the newest to
    /// have asked is the one whose curve is finished, and an older one throws
    /// `.superseded` at its next call, cancelled or not. Windows sampled with
    /// one sampler do not supersede each other.
    ///
    /// Each call takes a turn of its own in the queue, so a line's request
    /// goes ahead of the rest of a curve, and a curve waits, and is not
    /// stopped, while a result is worked out.
    public func sampler(
        of expression: Structure, over variable: Name, values: [Name: Double] = [:], for owner: RequestOwner
    ) -> PointSampler {
        let window = window(for: owner)
        return { points throws(EngineError) in
            try await self.heights(HeightsRequest(expression, of: variable, values: values, at: points), in: window)
        }
    }

    /// A sampler for one window of the curve `owner`, as above, that gives
    /// the engine's value of `expression` at places in the plane: `variable`
    /// is how far across, and `upward` how far up. A call for more places than
    /// one request may ask for of so long an expression makes several.
    public func sampler(
        of expression: Structure, over variable: Name, and upward: Name, values: [Name: Double] = [:],
        for owner: RequestOwner
    ) -> PlaneSampler {
        let window = window(for: owner)
        let most = HeightsRequest.maximumPlaces(of: expression)
        return { places throws(EngineError) in
            var heights: [Double?] = []
            for start in stride(from: 0, to: places.count, by: most) {
                let some = places[start..<min(start + most, places.count)]
                let rises = HeightsRequest.Rises(of: upward, some.map(\.height))
                heights += try await self.heights(
                    HeightsRequest(expression, of: variable, values: values, at: some.map(\.across), upward: rises),
                    in: window)
            }
            return heights
        }
    }
}
