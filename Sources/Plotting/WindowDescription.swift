extension PlotWindow {
    /// The window as VoiceOver reads it, each end to a hundredth or so of
    /// its span: "x from minus 10 to 10, y from minus 5 to 5".
    public var spoken: String {
        "x from \(Self.spoken(across)), y from \(Self.spoken(upward))"
    }

    private static func spoken(_ span: ClosedRange<Double>) -> String {
        let place = DecimalText.power(under: span.upperBound - span.lowerBound) - 2
        let ends = [span.lowerBound, span.upperBound].map { end in
            DecimalText(end, toPower: place)?.spoken ?? String(end)
        }
        return ends.joined(separator: " to ")
    }
}
