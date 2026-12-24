import ExpressionCore

/// What the keypad shows: a tab, and of the letters which case, and how a
/// press turns them. The caller keeps it and gives it to `KeypadView`, so it
/// stays as it is while the keypad goes from one line to another.
public struct KeypadFace: Hashable, Sendable {
    public private(set) var tab: KeypadTab
    /// Whether the letters are capitals, which lasts for one letter.
    public private(set) var isShifted = false

    public init(tab: KeypadTab = .basic) {
        self.tab = tab
    }

    /// The parts of the table that show, which between them fill the rows.
    var parts: [KeyPlace.Part] {
        switch tab {
        case .letters: [isShifted ? .capitals : .letters, .last]
        default: [.tab(tab), .digits, .last]
        }
    }

    /// Shows `tab`, with the letters not capitals.
    public mutating func choose(_ tab: KeypadTab) {
        self = KeypadFace(tab: tab)
    }

    /// Takes the press of a key with `action`. The tab stays whatever is
    /// typed, and capitals last for one letter.
    public mutating func press(_ action: KeyAction) {
        switch action {
        case .keypad(.shift): isShifted.toggle()
        case .edit(.insert(.name)): isShifted = false
        default: break
        }
    }
}

extension KeyAction {
    /// Whether the action only turns the keypad, and leaves the line, its
    /// cursor and its selection as they are.
    public var onlyTurnsTheKeypad: Bool { self == .keypad(.shift) }
}
