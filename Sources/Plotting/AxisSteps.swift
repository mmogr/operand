/// The places along one axis a graph draws a grid line and a label at: the
/// multiples, inside the span the window shows, of a step that is 1, 2 or 5
/// times a power of ten.
public struct AxisSteps: Hashable, Sendable {
    /// The places, in order.
    public let marks: [Mark]

    public struct Mark: Hashable, Sendable {
        public let value: Double
        public let label: DecimalText
    }

    /// The marks of the smallest step that keeps them `spacing` points or
    /// more apart along `length` points, and as far apart as `room`, in
    /// points, says each label needs. A step that leaves fewer than two is
    /// not taken for the labels' sake. There are none along no length.
    public init(over span: ClosedRange<Double>, length: Double, spacing: Double, room: (DecimalText) -> Double) {
        guard length > 0, spacing > 0 else {
            marks = []
            return
        }
        let pointsPerUnit = length / (span.upperBound - span.lowerBound)
        var step = Step(atLeast: min(spacing / length, 1) * (span.upperBound - span.lowerBound))
        var marks = step.marks(in: span)
        while let widest = marks.map({ room($0.label) }).max(), widest > step.value * pointsPerUnit {
            step = step.next
            let fewer = step.marks(in: span)
            guard fewer.count > 1 else { break }
            marks = fewer
        }
        self.marks = marks
    }
}

/// A step of 1, 2 or 5 times a power of ten.
private struct Step {
    let leading: Int
    let exponent: Int

    private init(leading: Int, exponent: Int) {
        self.leading = leading
        self.exponent = exponent
    }

    /// The smallest that is `length` or more.
    init(atLeast length: Double) {
        var step = Self(leading: 1, exponent: DecimalText.power(under: length))
        while step.value < length { step = step.next }
        self = step
    }

    var value: Double { DecimalText(units: leading, exponent: exponent).value }

    var next: Self {
        switch leading {
        case 1: Self(leading: 2, exponent: exponent)
        case 2: Self(leading: 5, exponent: exponent)
        default: Self(leading: 1, exponent: exponent + 1)
        }
    }

    /// Its multiples inside `span`. One more is tried at each end, as the
    /// division rounds.
    func marks(in span: ClosedRange<Double>) -> [AxisSteps.Mark] {
        guard let first = Int(exactly: (span.lowerBound / value).rounded(.up)),
            let last = Int(exactly: (span.upperBound / value).rounded(.down)), first - 1 <= last + 1
        else { return [] }
        return (first - 1...last + 1).compactMap { multiple in
            let label = DecimalText(units: multiple * leading, exponent: exponent)
            return span.contains(label.value) ? AxisSteps.Mark(value: label.value, label: label) : nil
        }
    }
}
