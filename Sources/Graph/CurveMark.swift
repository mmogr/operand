import ExpressionCore
import SwiftUI

/// A short length of a curve's line, in its colour and dash, by which its
/// line in the worksheet is known. That of an inequality is a small square of
/// its region, with the region's edge. That of a curve that is not drawn is
/// faint, with a cross on it.
public struct CurveMark: View {
    let style: CurveStyle
    let isDrawn: Bool
    public let comparison: Comparison?

    @Environment(\.colorSchemeContrast) private var contrast
    /// How long the line is, in points: it grows with the reader's text size, to no
    /// more than leaves the maths beside it the row.
    @ScaledMetric(relativeTo: .title2) private var length = Self.usualLength
    private static let usualLength = 28.0

    public init(_ style: CurveStyle, isDrawn: Bool, comparison: Comparison? = nil) {
        self.style = style
        self.isDrawn = isDrawn
        self.comparison = comparison
    }

    public var body: some View {
        let scale = min(length / Self.usualLength, 1.4)
        Canvas { context, size in
            context.scaleBy(x: scale, y: scale)
            let size = CGSize(width: size.width / scale, height: size.height / scale)
            let color = style.color.opacity(isDrawn ? 1 : CurveStyle.faint(isStrong: contrast == .increased))
            guard let comparison else {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: size.height / 2))
                line.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                return context.stroke(line, with: .color(color), style: style.stroke)
            }
            let square = Path(CGRect(x: (size.width - 16) / 2, y: (size.height - 16) / 2, width: 16, height: 16))
            context.fill(square, with: .color(color.opacity(0.4)))
            if contrast == .increased {
                // The lines the region has too.
                var inside = context
                inside.clip(to: square)
                inside.stroke(Self.hatching(size), with: .color(color.opacity(CurveStyle.hatch)), lineWidth: 1)
            }
            // Dashes of a length that puts one on each corner and two between.
            var edge = StrokeStyle(lineWidth: 2)
            if !CurveStyle.edge(comparison).dash.isEmpty { (edge.dash, edge.dashPhase) = ([4, 4], 2) }
            context.stroke(square, with: .color(color), style: edge)
        }
        .frame(width: Self.usualLength * scale, height: (comparison == nil ? 14 : 20) * scale)
        .overlay {
            if !isDrawn { Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(.white) }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(spoken))
    }

    /// Slanting lines across a mark of `size`, as those of its region.
    private static func hatching(_ size: CGSize) -> Path {
        Path { path in
            for start in stride(from: -size.height, to: size.width, by: 5) {
                path.move(to: CGPoint(x: start, y: size.height))
                path.addLine(to: CGPoint(x: start + size.height, y: 0))
            }
        }
    }

    /// What VoiceOver reads of it.
    public var spoken: String {
        guard let comparison else { return "Curve\(isDrawn ? "" : " not drawn"), \(style.spoken)" }
        let edge = CurveStyle.edge(comparison).dash.isEmpty ? "solid" : "dashed"
        return "Region\(isDrawn ? "" : " not drawn"), \(style.spokenColor), with a \(edge) edge"
    }
}
