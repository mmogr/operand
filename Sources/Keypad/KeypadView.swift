import SwiftUI

/// The keypad: the context row, and the rows of keys beneath it, drawn from
/// `KeyTable` in the `KeypadArrangement` for the width the view is given,
/// holding no key of its own. Every key grows with the space. A press sends the key's action to `send`. The
/// tab shown is the caller's (`KeypadFace`), who shows the tabs themselves too.
/// The context row shows what the caller gives it, as the path of a selection
/// or the suggestions for a slot. A key whose action
/// `isEnabled` refuses, one the caller cannot carry out yet, is drawn
/// dimmed and sends nothing. A key that types a letter, a constant or a
/// template shows it as `drawing` draws it, which the caller gives as the
/// worksheet does, and a key's accessibility label is its name in the table
/// whatever it shows. The key for a definition shows `function`, the name it would
/// define, if it is given. A key that offers others while it is held is a
/// `HoldingKey`. No key is on `fold`, where a phone's fold crosses a wide keypad
/// from top to bottom.
public struct KeypadView: View {
    let face: KeypadFace
    let isEnabled: (KeyAction) -> Bool
    let context: AnyView?
    let drawing: KeyDrawing?
    let function: String?
    let fold: ClosedRange<Double>?
    let emptyLine: (() -> Void)?
    let send: (KeyAction) -> Void

    public init(
        face: KeypadFace, isEnabled: @escaping (KeyAction) -> Bool = { _ in true }, context: AnyView? = nil,
        drawing: KeyDrawing? = nil, function: String? = nil, fold: ClosedRange<Double>? = nil,
        emptyLine: (() -> Void)? = nil, send: @escaping (KeyAction) -> Void
    ) {
        self.face = face
        self.isEnabled = isEnabled
        self.context = context
        self.drawing = drawing
        self.function = function
        self.fold = fold
        self.emptyLine = emptyLine
        self.send = send
    }

    /// The spec's graphite, behind the keypad and the app.
    public static let graphite = Color(red: 0x14 / 255, green: 0x16 / 255, blue: 0x1A / 255)
    /// The spec's amber, the one accent: on the key that works a line out,
    /// and the selected level of a path.
    public static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)
    static let spacing = 6.0

    /// The space the whole keypad is measured in.
    enum Space: Hashable { case keypad }

    public var body: some View {
        GeometryReader { space in
            let arrangement = KeypadArrangement(width: space.size.width)
            VStack(spacing: Self.spacing) {
                // The context row: what the caller gives, as a selection's path
                // or a slot's suggestions, or nothing.
                Group {
                    if let context { context } else { Color.clear }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                ForEach(Array(arrangement.rows(face).enumerated()), id: \.offset) { _, cells in
                    row(cells, in: arrangement, columns: arrangement.columns(in: space.size.width, fold: fold))
                }
            }
            .padding(Self.spacing)
        }
        .background(Self.graphite)
        .coordinateSpace(.named(Space.keypad))
    }

    /// Sends `key`'s action, if it is enabled.
    func press(_ key: Key) {
        guard isEnabled(key.action) else { return }
        send(key.action)
    }

    /// The keys of a row of `columns`.
    private func row(
        _ cells: [KeypadArrangement.Cell], in arrangement: KeypadArrangement, columns: KeypadArrangement.Columns
    ) -> some View {
        HStack(spacing: Self.spacing) {
            ForEach(cells, id: \.self) { cell in
                let covered = Double(cell.columns.count)
                let first = arrangement.columnAfterGap ?? 0
                let column = cell.columns.lowerBound < first ? columns.before : columns.after
                Group {
                    if let key = cell.key {
                        button(key)
                            .disabled(!isEnabled(key.action))
                            .accessibilityLabel(Text(key.name))
                    } else {
                        Color.clear
                    }
                }
                .frame(width: column * covered + Self.spacing * (covered - 1))
                .padding(.leading, cell.columns.lowerBound == arrangement.columnAfterGap ? columns.gap : 0)
            }
        }
    }
}

extension KeypadView {
    /// A key, which a tap presses; one that offers others while it is held; and
    /// backspace, which a press held empties the line with, where the caller
    /// takes that.
    @ViewBuilder
    private func button(_ key: Key) -> some View {
        let label = KeyLabel(key: key, drawing: drawing, function: function)
        let style = KeyStyle(tone: KeyTone(key.action))
        let held = KeyTable.held(on: key)
        if key.action == .edit(.backspace), let emptyLine {
            HeldButton(holdName: KeyTable.emptyingTheLine, hold: emptyLine, press: { press(key) }, label: { label })
                .buttonStyle(style)
        } else if key.label == "7", ProcessInfo.processInfo.environment["OPERAND_PROBE"]?.contains("plain") == true {
            // For the probe of #366: no button, so nothing is drawn pressed.
            label.modifier(KeyGround(tone: KeyTone(key.action), isPressed: false))
                .onTapGesture { press(key) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("7")
                .accessibilityAddTraits(.isButton)
        } else if held.isEmpty {
            Button(action: { press(key) }, label: { label }).buttonStyle(style)
        } else {
            HoldingKey(key: key, held: held, label: label, press: press)
        }
    }
}

/// A key's template, letter or constant as `drawing` draws it, or its label as
/// text, with its limits small at its right when it has them; or the start of
/// the definition of `function`.
struct KeyLabel: View {
    let key: Key
    let drawing: KeyDrawing?
    let function: String?

    var body: some View {
        if let drawing, let template = key.template { drawing.template(template) } else { text }
    }

    private var text: some View {
        HStack(spacing: 1) {
            if key.action == .keypad(.defineFunction) {
                HStack(spacing: 0) {
                    ForEach(KeyTable.definition(of: function), id: \.self) { part in
                        if let kind = part.letter, let drawing {
                            drawing.letter(part.text, kind)
                        } else {
                            Text(part.text).fontWeight(.semibold)
                        }
                    }
                }
            } else if let kind = key.letter, let drawing {
                drawing.letter(key.label, kind)
            } else {
                Text(key.label).fontWeight(key.isSign ? .semibold : nil)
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
        .padding(.horizontal, 5)
    }
}

/// A key filling its cell in the colour of its tone, drawn pressed in the
/// frame it is touched, and dimmed when it is disabled.
private struct KeyStyle: ButtonStyle {
    let tone: KeyTone

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(KeyGround(tone: tone, isPressed: configuration.isPressed))
    }
}

/// What a key is drawn on, as `KeyStyle` says.
struct KeyGround: ViewModifier {
    let tone: KeyTone
    let isPressed: Bool
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(tone.ink)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(tone.ground)
                    .opacity(isPressed ? 0.6 : 1)
            )
            .opacity(isEnabled ? 1 : 0.35)
            .contentShape(Rectangle())
    }
}

#Preview {
    KeypadView(face: KeypadFace(), send: { _ in })
}
