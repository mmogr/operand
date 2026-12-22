import Plotting

/// A curve the graph is asked to draw: which it is, and the sampler its
/// heights come from.
public struct PlottedCurve: Identifiable, Sendable {
    /// Which curve it is, however its function changes, so it keeps its
    /// colour.
    public let id: Int
    /// Changes whenever the function the sampler gives does, as a sampler
    /// cannot be compared with another.
    public let revision: Int
    public let sampler: PointSampler

    public init(id: Int, revision: Int, sampler: @escaping PointSampler) {
        self.id = id
        self.revision = revision
        self.sampler = sampler
    }
}
