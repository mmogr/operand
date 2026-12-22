/// Heights and distances as they are seen in a window: 0 is its bottom or
/// left edge and 1 its top or right.
struct SampleScale {
    let window: PlotWindow

    func across(_ distance: Double) -> Double {
        distance / width
    }

    /// The height of `value`, held to one window's height above and below the
    /// window: how far away a point off the screen is does not matter, only
    /// that it is.
    func height(_ value: Double) -> Double {
        min(max(rise(value), -1), 2)
    }

    /// The height of `value` from the middle of the window, however far.
    func fromMiddle(_ value: Double) -> Double {
        rise(value) - 0.5
    }

    /// How far apart two samples are seen to be in height: 0 if either has no
    /// value.
    func change(_ left: Sample, _ right: Sample) -> Double {
        guard let first = left.height, let second = right.height else { return 0 }
        return abs(height(second) - height(first))
    }

    private var width: Double {
        window.across.upperBound - window.across.lowerBound
    }

    private func rise(_ value: Double) -> Double {
        (value - window.upward.lowerBound) / (window.upward.upperBound - window.upward.lowerBound)
    }
}
