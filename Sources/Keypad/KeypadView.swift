import SwiftUI

/// The keypad: the context row, the template row with its pages key, and
/// the grid of six columns, drawn from `KeyTable` through
/// `KeypadArrangement`, holding no key of its own. Every key grows with the
/// space the view is given, and the arrangement is the same at every size.
/// A press sends the key's action to `send`; the page and the layer shown
/// are the caller's state, which a press turns (`KeypadFace`). The context row shows what
/// the caller gives it, as the path of a selection or the suggestions for
/// a slot. A key whose action
/// `isEnabled` refuses, one the caller cannot carry out yet, is drawn
/// dimmed and sends nothing. A key that types a letter or a constant shows
/// it as `letter` draws it, which the caller gives as the worksheet does,
/// and a key's accessibility label is its name in the table whatever it
/// shows. The key for a definition shows `function`, the name it would
/// define, if it is given.
public struct KeypadView: View {
    let face: KeypadFace
    let isEnabled: (KeyAction) -> Bool
    let context: AnyView?
    let letter: ((String, KeyLetter) -> Text)?
    let function: String?
    let send: (KeyAction) -> Void

    public init(
        face: KeypadFace, isEnabled: @escaping (KeyAction) -> Bool = { _ in true }, context: AnyView? = nil,
        letter: ((String, KeyLetter) -> Text)? = nil, function: String? = nil, send: @escaping (KeyAction) -> Void
    ) {
        self.face = face
        self.isEnabled = isEnabled
        self.context = context
        self.letter = letter
        self.function = function
        self.send = send
    }

    /// The spec's graphite, behind the keypad and the app.
    public static let graphite = Color(red: 0x14 / 255, green: 0x16 / 255, blue: 0x1A / 255)
    /// The spec's amber, the one accent: on the key that works a line out,
    /// and the selected level of a path.
    public static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)
    static let spacing = 6.0

    public var body: some View {
        Grid(horizontalSpacing: Self.spacing, verticalSpacing: Self.spacing) {
            // The context row: what the caller gives, as a selection's path
            // or a slot's suggestions, or nothing.
            GridRow {
                Group {
                    if let context { context } else { Color.clear }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .gridCellColumns(KeypadArrangement.columns)
            }
            row(KeypadArrangement.templateRow(page: face.page, layer: face.layer))
            ForEach(Array(KeypadArrangement.grid(face.layer).enumerated()), id: \.offset) { _, cells in row(cells) }
        }
        .padding(Self.spacing)
        .background(Self.graphite)
    }

    /// Sends `key`'s action, if it is enabled.
    func press(_ key: Key) {
        guard isEnabled(key.action) else { return }
        send(key.action)
    }

    private func row(_ cells: [KeypadArrangement.Cell]) -> some View {
        GridRow {
            ForEach(cells, id: \.self) { cell in
                Group {
                    if let key = cell.key {
                        Button {
                            press(key)
                        } label: {
                            KeyLabel(key: key, letter: letter, function: function)
                        }
                        .buttonStyle(KeyStyle(prominent: key.action == .keypad(.execute)))
                        .disabled(!isEnabled(key.action))
                        .accessibilityLabel(Text(key.name))
                    } else {
                        Color.clear
                    }
                }
                .gridCellColumns(cell.columns.count)
            }
        }
    }
}

/// A key's label, a letter or a constant as `letter` draws it, with its limits small at
/// its right when it has them; or the start of the definition of `function`.
private struct KeyLabel: View {
    let key: Key
    let letter: ((String, KeyLetter) -> Text)?
    let function: String?

    var body: some View {
        HStack(spacing: 1) {
            if key.action == .keypad(.defineFunction) {
                HStack(spacing: 0) {
                    ForEach(KeyTable.definition(of: function), id: \.self) { part in
                        if let kind = part.letter, let letter { letter(part.text, kind) } else { Text(part.text) }
                    }
                }
            } else if let kind = key.letter, let letter {
                letter(key.label, kind)
            } else {
                Text(key.label)
            }
            if let limits = key.limits {
                VStack(spacing: 0) {
                    Text(limits.upper)
                    Text(limits.lower)
                }
                .font(.caption2)
            }
        }
        .font(.title3)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

/// A key filling its cell, drawn pressed in the frame it is touched, and
/// dimmed when it is disabled.
private struct KeyStyle: ButtonStyle {
    let prominent: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(prominent ? KeypadView.graphite : Color.white)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(prominent ? KeypadView.amber : Color.white.opacity(0.12))
                    .opacity(configuration.isPressed ? 0.6 : 1)
            )
            .opacity(isEnabled ? 1 : 0.35)
            .contentShape(Rectangle())
    }
}

#Preview {
    KeypadView(face: KeypadFace()) { _ in }
}
