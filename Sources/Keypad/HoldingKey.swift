import SwiftUI

/// A key that offers others while a finger is held on it, in a row over it. A
/// press sends the key itself as the finger lifts, as any other key's does. Held
/// for `delay` it shows the row, and what the finger is on when it lifts is sent:
/// one of the row, or the key itself if the finger has not left it, so that a
/// slow press is still a press. A finger that lifts anywhere else sends nothing.
///
/// VoiceOver has the key as a button with an action for each of the others, by
/// its name. The row itself is not read.
struct HoldingKey: View {
    let key: Key
    let held: [Key]
    let label: KeyLabel
    let press: (Key) -> Void

    /// How long the finger is on the key before the row is shown.
    static let delay = Duration.milliseconds(300)
    /// Where the finger is, from the key's top left, until it lifts or the
    /// system takes the touch.
    @GestureState private var finger: CGPoint?
    @State private var isOpen = false
    /// How large what it offers would be for the reader's text, in points.
    @ScaledMetric(relativeTo: .footnote) private var wanted = OfferedMarks.usual

    var body: some View {
        GeometryReader { space in
            let bounds = CGRect(origin: .zero, size: space.size)
            let keypad = space.bounds(of: .named(KeypadView.Space.keypad)) ?? bounds
            let row = HeldRow(held.count, over: bounds, within: keypad)
            let choice = finger.flatMap(row.choice)
            let size = OfferedMarks.size(wanted: wanted, on: space.size.height, isOverASign: isOverASign)
            label
                .padding(.top, clearance(of: size)).padding(.trailing, isBeside ? 6 : 0)
                .frame(width: space.size.width, height: space.size.height)
                .overlay(alignment: .topTrailing) {
                    OfferedMarks(marks: held.map(\.mark), isSlanted: key.isCall, size: size)
                }
                .modifier(KeyGround(tone: KeyTone(key.action), isPressed: choice == .key))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($finger) { touch, finger, _ in finger = touch.location }
                        .onEnded { touch in lift(row.choice(at: touch.location)) }
                )
                .overlay(alignment: .topLeading) {
                    if isOpen {
                        HeldKeys(keys: held, drawing: label.drawing, growth: label.growth, row: row, choice: choice)
                    }
                }
        }
        .task(id: finger != nil) {
            isOpen = false
            guard finger != nil, (try? await Task.sleep(for: Self.delay)) != nil else { return }
            isOpen = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(key.name))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { press(key) }
        .accessibilityActions {
            ForEach(held, id: \.self) { other in
                Button(other.name) { press(other) }
            }
        }
    }

    private var isOverASign: Bool { key.template == nil && !key.isCall }

    /// Whether its label is beside the one mark in its corner at the usual text size, a
    /// little to the left, and level with those of the keys around it.
    private var isBeside: Bool { held.count == 1 && !key.isCall }

    /// What is left clear above the label for marks `size` points large. A call's brackets
    /// are as tall as the room it has, and no other label is. One beside its mark gets to
    /// it as it grows.
    private func clearance(of size: Double) -> Double {
        let marks = OfferedMarks.top + size * OfferedMarks.ground
        if key.isCall { return marks }
        return (marks - 3) * (isBeside ? min(1, (label.growth - 1) * 2) : 1)
    }

    private func lift(_ choice: HeldRow.Choice?) {
        switch choice {
        case .key: press(key)
        case .offered(let index) where isOpen: press(held[index])
        case .offered, nil: break
        }
        isOpen = false
    }
}

/// What a key offers while it is held, small at the top of it on a ground of its own,
/// so it reads as more than the key's own label and not as a part of that.
struct OfferedMarks: View {
    let marks: [String]
    let isSlanted: Bool
    /// How large they are, in points.
    let size: Double
    @Environment(\.colorSchemeContrast) private var contrast

    /// How large they are at the usual text size, in points.
    nonisolated static let usual = 13.0
    /// How far beneath the key's top their ground begins, in points, and how many times as
    /// tall as they are it is.
    static let top = 2.0
    static let ground = 1.1

    /// How large they are on a key `height` points tall: as `wanted`, or as large
    /// as leaves the key's own label half of it. A sign needs no more than that. A power or
    /// a call has a little more, as it would otherwise get smaller as the text grows.
    nonisolated static func size(wanted: Double, on height: Double, isOverASign: Bool) -> Double {
        min(wanted, height * (isOverASign ? 0.4 : 0.34))
    }

    var body: some View {
        Text(marks.joined())
            .font(.system(size: size, weight: .medium)).italic(isSlanted).tracking(size / 13)
            .lineLimit(1).minimumScaleFactor(0.5)
            .padding(.horizontal, 5)
            .frame(height: size * Self.ground)
            .background(.white.opacity(contrast == .increased ? 0.25 : 0.12), in: Capsule())
            .foregroundStyle(.white.opacity(contrast == .increased ? 1 : 0.85))
            .padding(.top, Self.top).padding(.horizontal, 2)
            .allowsHitTesting(false)
    }
}

/// The keys a held key offers, outlined to stand off those they cover, the one
/// the finger is on in amber.
private struct HeldKeys: View {
    let keys: [Key]
    let drawing: KeyDrawing?
    let growth: Double
    let row: HeldRow
    let choice: HeldRow.Choice?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: KeypadView.spacing) {
            ForEach(Array(keys.enumerated()), id: \.element) { index, key in
                KeyLabel(key: key, drawing: drawing, growth: growth)
                    .modifier(KeyGround(tone: choice == .offered(index) ? .execute : .digit, isPressed: false))
            }
        }
        .frame(width: row.frame.width, height: row.frame.height)
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(KeypadView.graphite)
                .stroke(.white.opacity(contrast == .increased ? 0.6 : 0.3), lineWidth: 1)
                .padding(-KeypadView.spacing)
                .shadow(color: .black.opacity(0.6), radius: 10, y: 3)
        }
        .offset(x: row.frame.minX, y: row.frame.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Where the keys a key offers are while it is held: a row over it, each as large
/// as it is, no part of it beyond the keypad's sides. A rule about places, kept
/// apart from the view that draws it.
struct HeldRow: Hashable {
    /// What a finger is on.
    enum Choice: Hashable {
        /// The key held.
        case key
        /// One of those it offers, from the left.
        case offered(Int)
    }

    let frame: CGRect
    private let key: CGRect
    private let count: Int

    /// How far beyond the key's sides a finger still presses it.
    private static let reach = 20.0

    init(_ count: Int, over key: CGRect, within keypad: CGRect) {
        let spacing = KeypadView.spacing
        let width = key.width * Double(count) + spacing * Double(count - 1)
        let (least, most) = (keypad.minX + spacing, keypad.maxX - spacing - width)
        frame = CGRect(
            x: max(least, min(key.midX - width / 2, most)), y: key.minY - spacing - key.height, width: width,
            height: key.height)
        self.key = key
        self.count = count
    }

    /// What a finger at `place` is on. The row takes it from the key's top to a
    /// key's height above the row, and to half a key beyond its ends.
    func choice(at place: CGPoint) -> Choice? {
        guard place.y < key.minY else {
            return key.insetBy(dx: -Self.reach, dy: -Self.reach).contains(place) ? .key : nil
        }
        guard frame.insetBy(dx: -key.width / 2, dy: -key.height).contains(place) else { return nil }
        let column = ((place.x - frame.minX) / (frame.width / Double(count))).rounded(.down)
        return .offered(max(0, min(count - 1, Int(column))))
    }
}
