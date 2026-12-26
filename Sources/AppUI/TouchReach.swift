import Editor
import SwiftUI

/// How far outside itself a line's maths, and its answer, takes a touch, so that a
/// finger need not be on the strokes of a short one. It goes by the size of the
/// maths alone and is never measured, as what is measured in a row and then changes
/// the row may never settle.
enum TouchReach {
    /// How far the maths takes one above and beneath: the row's own space there
    /// (`LineGround`). An answer beneath the maths is over it, and so has the touches
    /// on itself.
    static func row(pointSize: Double) -> Double { pointSize / 3 }

    /// The space between a line and an answer beneath it.
    static func between(pointSize: Double) -> Double { pointSize / 4 }

    /// How far either takes one at its sides, with maths `fontSize` tall as it is drawn:
    /// as far as a selection is outlined.
    static func side(fontSize: Double) -> Double { ExpressionView.outset(fontSize: fontSize) }

    /// How far an answer takes one: to the foot of the row, and up no further than
    /// maths it is beneath.
    static func ofAnswer(pointSize: Double, side: Double) -> EdgeInsets {
        EdgeInsets(
            top: between(pointSize: pointSize), leading: side, bottom: row(pointSize: pointSize), trailing: side)
    }
}

extension EdgeInsets {
    static prefix func - (one: EdgeInsets) -> EdgeInsets {
        EdgeInsets(top: -one.top, leading: -one.leading, bottom: -one.bottom, trailing: -one.trailing)
    }
}
