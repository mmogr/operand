import ExpressionCore
import SwiftUI

/// How a curve is told from the others: a colour, and a dash for a reader
/// who cannot tell the colours apart. Twelve slots differ in one or both,
/// and the slots after them repeat. The first is the spec's amber, and all
/// are at least three to one against its graphite.
public struct CurveStyle: Hashable, Sendable {
    /// The style's place in the order.
    public let slot: Int

    public init(slot: Int) { self.slot = slot }

    var color: Color { Self.colors[slot % Self.colors.count] }

    /// The lengths drawn and left out in turn, in points; none is a solid
    /// line.
    var dash: [CGFloat] { Self.dashes[slot % Self.dashes.count] }

    var stroke: StrokeStyle { StrokeStyle(lineWidth: 2.5, lineCap: .butt, lineJoin: .round, dash: dash) }

    /// The line at the edge of an inequality's region: dashed where the edge is
    /// not in it, as for < and >, and solid where it is.
    static func edge(_ comparison: Comparison) -> StrokeStyle {
        let isStrict = comparison == .less || comparison == .greater
        return StrokeStyle(lineWidth: 2.5, lineCap: .butt, lineJoin: .round, dash: isStrict ? dashes[1] : [])
    }

    /// How much of its colour a region is shaded with, so that the grid and
    /// other curves are read through it: as much as leaves each curve three to
    /// one against a region of any colour.
    static let shade = 0.19

    /// How much of its colour the lines across a region have, with Increase
    /// Contrast: as much as is three to one against the ground and the shade.
    static let hatch = 0.87

    /// How strong the mark of a curve that is not drawn is, under its cross.
    static func faint(isStrong: Bool) -> Double { isStrong ? 0.8 : 0.5 }

    /// The colour in words.
    var spokenColor: String { Self.names[slot % Self.names.count] }

    /// The colour and the dash in words: "amber, solid".
    public var spoken: String {
        "\(spokenColor), \(["solid", "dashed", "dotted", "dashed and dotted"][slot % 4])"
    }

    private static let names = ["amber", "blue", "orange", "green", "violet", "pink"]
    private static let colors = [0xFFB547, 0x3987E5, 0xD95926, 0x199E70, 0x9085E9, 0xD55181].map(Color.init(hex:))
    private static let dashes: [[CGFloat]] = [[], [9, 5], [2, 5], [14, 5, 2, 5]]
}

/// The colours the graph itself is drawn in, the lines and numbers stronger
/// with Increase Contrast.
enum GraphColors {
    /// The spec's graphite.
    static let ground = Color(hex: 0x14161A)
    static func grid(isStrong: Bool) -> Color { .white.opacity(isStrong ? 0.3 : 0.1) }
    static func axis(isStrong: Bool) -> Color { .white.opacity(isStrong ? 0.8 : 0.5) }
    static func label(isStrong: Bool) -> Color { .white.opacity(isStrong ? 1 : 0.75) }
}

extension Color {
    fileprivate init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
