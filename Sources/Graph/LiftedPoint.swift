import SwiftUI

/// A marked point's label held and lifted, to be dropped on the worksheet's
/// lines: which curve it is of and where on it. Only this app is given it,
/// and as data and not as text, so a drop on another app or on a field that
/// takes text does nothing.
public struct LiftedPoint: Hashable, Sendable, Codable, Transferable {
    private let curve: Int
    private let across: Double
    private let height: Double

    /// `nil` for a point whose height is not known, which cannot be written
    /// as a pair.
    public init?(_ point: GraphPoint) {
        guard let curve = point.curves.first, point.height != nil else { return nil }
        self.curve = curve
        across = point.place.across
        height = point.place.height
    }

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .init(exportedAs: "com.mattogrady.operand.point")).visibility(.ownProcess)
    }
}
