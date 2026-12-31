import SwiftUI

/// Where an expression's caret is, for what it scrolls in to keep in sight: in
/// points from the expression's left edge, or `nil` where it has none.
public enum CaretPlace: PreferenceKey {
    public static let defaultValue: Double? = nil

    public static func reduce(value: inout Double?, nextValue: () -> Double?) {
        value = value ?? nextValue()
    }
}

/// The box of an expression's caret, for a view around it that is taller than
/// there is room for and is to show the row the caret is in.
public enum CaretBounds: PreferenceKey {
    public static let defaultValue: Anchor<CGRect>? = nil

    public static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}
