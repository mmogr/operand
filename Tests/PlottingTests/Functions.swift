/// The functions the tests plot, as Plotting's tests may import no Foundation.
/// A sine is reduced by the nearest quarter turn, then its series is summed.
func sine(_ value: Double) -> Double {
    let turns = (value / (.pi / 2)).rounded()
    let rest = value - turns * (.pi / 2)
    let quarter = Int(turns.truncatingRemainder(dividingBy: 4) + 4) % 4
    let value = quarter.isMultiple(of: 2) ? series(rest, from: 1) : series(rest, from: 0)
    return quarter < 2 ? value : -value
}

func tangent(_ value: Double) -> Double? {
    let below = cosine(value)
    return below == 0 ? nil : sine(value) / below
}

func cosine(_ value: Double) -> Double {
    sine(value + .pi / 2)
}

/// e to the power `x`: its series at x over 1,024, squared ten times.
func exponential(_ value: Double) -> Double {
    guard value < 710 else { return .infinity }
    guard value > -745 else { return 0 }
    let small = value / 1_024
    var term = 1.0
    var total = 1.0
    for count in 1...12 {
        term *= small / Double(count)
        total += term
    }
    for _ in 0..<10 { total *= total }
    return total
}

/// The logarithm of a number above 0: its power of two, and the series for
/// what is left.
func logarithm(_ value: Double) -> Double {
    let ratio = (value.significand - 1) / (value.significand + 1)
    var total = 0.0
    for power in stride(from: 41, through: 1, by: -2) { total = total * ratio * ratio + 1 / Double(power) }
    return Double(value.exponent) * 0.693_147_180_559_945_3 + 2 * ratio * total
}

/// The angle whose tangent is `x`: halved five times, then its series.
func arctangent(_ value: Double) -> Double {
    var rest = value
    for _ in 0..<5 { rest /= 1 + (1 + rest * rest).squareRoot() }
    let square = rest * rest
    return 32 * rest * (1 - square * (1.0 / 3 - square * (1.0 / 5 - square * (1.0 / 7 - square / 9))))
}

/// The alternating series of x's powers over their factorials: the sine from
/// power 1, the cosine from power 0.
private func series(_ value: Double, from power: Int) -> Double {
    var term = power == 1 ? value : 1
    var total = term
    for count in stride(from: power + 2, through: power + 20, by: 2) {
        term *= -value * value / Double(count * (count - 1))
        total += term
    }
    return total
}
