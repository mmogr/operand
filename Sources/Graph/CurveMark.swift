import SwiftUI

/// A short length of a curve's line, in its colour and dash, by which its
/// line in the worksheet is known. That of a curve that is not drawn is
/// faint, with a cross on it.
public struct CurveMark: View {
    let style: CurveStyle
    let isDrawn: Bool

    public init(_ style: CurveStyle, isDrawn: Bool) {
        self.style = style
        self.isDrawn = isDrawn
    }

    public var body: some View {
        Canvas { context, size in
            var line = Path()
            line.move(to: CGPoint(x: 0, y: size.height / 2))
            line.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(line, with: .color(style.color.opacity(isDrawn ? 1 : 0.5)), style: style.stroke)
        }
        .frame(width: 28, height: 14)
        .overlay {
            if !isDrawn { Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(.white) }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(isDrawn ? "Curve, \(style.spoken)" : "Curve not drawn, \(style.spoken)"))
    }
}
