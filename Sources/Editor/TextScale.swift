import SwiftUI

/// How many times as large as at the usual text size the reader has text, 1 at
/// that: how far maths is scaled, and what is drawn beside it or measured by it.
///
/// It is the one place this scale is declared. The system rounds a scaled metric to
/// whole pixels, so one that starts from 1 goes in steps of a half or a third,
/// and stays at 1 on an iPhone with two pixels to a point until text is a quarter
/// larger. This starts from a length no pixel makes a difference to.
@propertyWrapper
public struct TextScale: DynamicProperty {
    private static let usual = 1000.0
    @ScaledMetric(relativeTo: .title2) private var length = Self.usual

    public init() {}

    public var wrappedValue: Double { length / Self.usual }
}
