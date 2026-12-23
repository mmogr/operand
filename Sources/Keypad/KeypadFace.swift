import ExpressionCore

/// What the keypad shows: a page of the template row and a layer of the
/// grid, and how a press turns them. The caller keeps it and gives it to
/// `KeypadView`, so it stays as it is while the keypad goes from one line to
/// another.
public struct KeypadFace: Hashable, Sendable {
    /// The page of the template row, counted from 0.
    public private(set) var page: Int
    public private(set) var layer: GridLayer

    public init(page: Int = 0, layer: GridLayer = .digits) {
        self.page = page
        self.layer = layer
    }

    /// Takes the press of a key with `action`. The letters stay after one is
    /// typed, and capitals last for one letter. The functions go back to the
    /// digits once anything is inserted, since an argument or an operation
    /// comes next.
    public mutating func press(_ action: KeyAction) {
        switch action {
        case .keypad(.nextPage): page = (page + 1) % KeyTable.pageCount
        case .keypad(.digits), .keypad(.defineFunction): layer = .digits
        case .keypad(.letters): layer = .letters
        case .keypad(.functions): layer = .functions
        case .keypad(.shift): layer = layer == .capitals ? .letters : .capitals
        case .edit(.insert(.name)) where layer == .capitals: layer = .letters
        case .edit(let edit) where layer == .functions && edit != .backspace: layer = .digits
        default: break
        }
    }
}

extension KeyAction {
    /// Whether the action only turns the keypad, and leaves the line, its
    /// cursor and its selection as they are.
    public var onlyTurnsTheKeypad: Bool {
        switch self {
        case .keypad(.nextPage), .keypad(.digits), .keypad(.letters), .keypad(.functions), .keypad(.shift): true
        default: false
        }
    }
}
