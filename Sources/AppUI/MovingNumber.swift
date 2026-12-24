import Editor
import ExpressionCore
import SwiftUI
import Worksheet

/// The definition a slider moves, `a := 2.0`, drawn over the line it is of
/// while the line keeps the room it had (`HeldAnswers`). Its number has the
/// digits after the point that the slider's step has (`Slider.moving`), so
/// only the digits change. It has no caret, and takes no touch.
struct MovingNumber: View {
    let session: Session
    let line: Worksheet::Line
    let pointSize: Double

    var body: some View {
        HStack(alignment: .center) {
            if let plot = line.plot { PlotMark(session: session, line: line, plot: plot).hidden() }
            SidewaysScroll { _ in ExpressionView(tree, pointSize: pointSize) }
        }
        .allowsHitTesting(false)
    }

    private var tree: ExpressionTree {
        session.sliders.first { $0.id == line.id }?.moving ?? line.expression
    }
}
