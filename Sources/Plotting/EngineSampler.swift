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
}
