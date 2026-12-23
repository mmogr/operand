import SwiftUI

/// Where an expression's caret is, for what it scrolls in to keep in sight: in
/// points from the expression's left edge, or `nil` where it has none.
public enum CaretPlace: PreferenceKey {
    public static let defaultValue: Double? = nil

    public static func reduce(value: inout Double?, nextValue: () -> Double?) {
        value = value ?? nextValue()
    }
}
