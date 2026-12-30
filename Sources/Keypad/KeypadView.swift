import SwiftUI

/// The keypad: rows of keys, drawn from `KeyTable` in the `KeypadArrangement`
/// for the width the view is given, holding no key of its own. Every key grows
/// with the space. A press sends the key's action to `send`. The tab shown is
/// the caller's (`KeypadFace`), who shows the tabs themselves too. A key whose
/// action `isEnabled` refuses, one the caller cannot carry out yet, is drawn
/// dimmed and sends nothing. A key that types a letter, a constant or a
/// template shows it as `drawing` draws it, which the caller gives as the
/// worksheet does, and a key's accessibility label is its name in the table
/// whatever it shows. The key for a definition shows `function`, the name it
/// would define, if it is given. A key that offers others while it is held is a
/// `HoldingKey`. No key is on `fold`, where a phone's fold crosses a wide
/// keypad from top to bottom.
public struct KeypadView: View {
    let face: KeypadFace
    let isEnabled: (KeyAction) -> Bool
    let drawing: KeyDrawing?
    let function: String?
    let fold: ClosedRange<Double>?
    let emptyLine: (() -> Void)?
    let send: (KeyAction) -> Void

    public init(
        face: KeypadFace, isEnabled: @escaping (KeyAction) -> Bool = { _ in true },
        drawing: KeyDrawing? = nil, function: String? = nil, fold: ClosedRange<Double>? = nil,
        emptyLine: (() -> Void)? = nil, send: @escaping (KeyAction) -> Void
    ) {
        self.face = face
        self.isEnabled = isEnabled
        self.drawing = drawing
        self.function = function
        self.fold = fold
        self.emptyLine = emptyLine
        self.send = send
    }

    /// The spec's graphite, behind the keypad and the app. It, the amber and the
    /// space between two keys are constants that belong to no actor, so a rule
    /// that is not a view's, such as `KeyTone` or `KeypadArrangement`, reads them.
    nonisolated public static let graphite = Color(red: 0x14 / 255, green: 0x16 / 255, blue: 0x1A / 255)
    /// The spec's amber, the one accent: on the key that works a line out,
    /// and the tools for a line.
    nonisolated public static let amber = Color(red: 0xFF / 255, green: 0xB5 / 255, blue: 0x47 / 255)
    nonisolated static let spacing = 6.0
    /// How tall the digits are, in points: the letters on keys grow with them, and
    /// are never smaller than they are at the usual text size.
    @ScaledMetric(relativeTo: .title3) private var digits = Self.usualDigits
    private static let usualDigits = 20.0

    /// The space the whole keypad is measured in.
    enum Space: Hashable { case keypad }

    public var body: some View {
        GeometryReader { space in
            let arrangement = KeypadArrangement(width: space.size.width)
            VStack(spacing: Self.spacing) {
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
                let width = column * covered + Self.spacing * (covered - 1)
                Group {
                    if let key = cell.key {
                        button(key, growth: growth(of: key, in: width, column: min(columns.before, columns.after)))
                            .disabled(!isEnabled(key.action))
                            .accessibilityLabel(Text(key.name))
                    } else {
                        Color.clear
                    }
                }
                .frame(width: width)
                .padding(.leading, cell.columns.lowerBound == arrangement.columnAfterGap ? columns.gap : 0)
            }
        }
    }
}

extension KeypadView {
    /// How many times as large as at the usual text size the letters on `key` are,
    /// a key `width` points across where one column is `column`. The start of a
    /// definition has no room to grow.
    private func growth(of key: Key, in width: Double, column: Double) -> Double {
        let growth = key.action == .keypad(.defineFunction) ? 1 : max(1, digits / Self.usualDigits)
        guard growth > 1, key.letter == .function, let drawing else { return growth }
        let names = KeyTable.keys.filter { $0.letter == .function }.map(\.label)
        let margins = 2 * KeyLabel.margin
        let sizes = WordSize(names: names, room: column - margins, growth: growth, width: drawing.nameWidth)
        return sizes.size(ofWidth: drawing.nameWidth(key.label), in: width - margins)
    }

    /// A key, which a tap presses; one that offers others while it is held; and
    /// backspace, which a press held empties the line with, where the caller
    /// takes that.
    @ViewBuilder
    private func button(_ key: Key, growth: Double) -> some View {
        let label = KeyLabel(key: key, drawing: drawing, function: function, growth: growth)
        let style = KeyStyle(tone: KeyTone(key.action))
        let held = KeyTable.held(on: key)
        if key.action == .edit(.backspace), let emptyLine {
            HeldButton(holdName: KeyTable.emptyingTheLine, hold: emptyLine, press: { press(key) }, label: { label })
                .buttonStyle(style)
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
    /// How many times as large as at the usual text size its letters are.
    var growth = 1.0

    /// What is left clear at each side of it, in points.
    static let margin = 5.0

    var body: some View {
        if let drawing, let template = key.template { drawing.template(template) } else { text }
    }

    private var text: some View {
        HStack(spacing: 1) {
            if key.action == .keypad(.defineFunction) {
                HStack(spacing: 0) {
                    ForEach(KeyTable.definition(of: function), id: \.self) { part in
                        if let kind = part.letter, let drawing {
                            drawing.letter(part.text, kind, growth)
                        } else {
                            Text(part.text).fontWeight(.semibold)
                        }
                    }
                }
            } else if let kind = key.letter, let drawing {
                drawing.letter(key.label, kind, growth)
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
        .padding(.horizontal, Self.margin)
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
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let isStrong = contrast == .increased
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(tone.ink)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(tone.ground)
                    .opacity(isPressed ? KeyTone.pressed : 1)
            )
            .overlay {
                if isStrong { RoundedRectangle(cornerRadius: 10).strokeBorder(tone.edge) }
            }
            .opacity(isEnabled ? 1 : KeyTone.dimmed(isStrong: isStrong))
            .contentShape(Rectangle())
    }
}

#Preview {
    KeypadView(face: KeypadFace(), send: { _ in })
}
