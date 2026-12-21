/// A rectangle in a layout's space: in ems of the line's font size, across
/// to the right and down from the top left of the line.
public struct Rect: Hashable, Sendable {
    public var left: Double
    public var top: Double
    public var width: Double
    public var height: Double

    public init(left: Double, top: Double, width: Double, height: Double) {
        self.left = left
        self.top = top
        self.width = width
        self.height = height
    }

    public var right: Double { left + width }
    public var bottom: Double { top + height }

    /// The rectangle moved across by `across` and down by `down`.
    func moved(across: Double, down: Double) -> Rect {
        Rect(left: left + across, top: top + down, width: width, height: height)
    }
}
