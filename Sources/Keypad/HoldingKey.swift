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
    /// What a call's label leaves clear above it for what the key offers, in points,
    /// as its brackets are as high as that at the key's side.
    private static let offeredHeight = 11.0

    /// Where the finger is, from the key's top left, until it lifts or the
    /// system takes the touch.
    @GestureState private var finger: CGPoint?
    @State private var isOpen = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        GeometryReader { space in
            let bounds = CGRect(origin: .zero, size: space.size)
            let keypad = space.bounds(of: .named(KeypadView.Space.keypad)) ?? bounds
            let row = HeldRow(held.count, over: bounds, within: keypad)
            let choice = finger.flatMap(row.choice)
            label
                .padding(.top, clearance)
                .modifier(KeyGround(tone: KeyTone(key.action), isPressed: choice == .key))
                .overlay(alignment: .topTrailing) { offered }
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

    /// What is left clear above the label. A power of e is clear of the corner at the
    /// usual text size, and is where it would be with nothing there; its exponent gets
    /// to the corner as it grows. A sign never does.
    private var clearance: Double {
        if key.isCall { return Self.offeredHeight }
        return key.template == nil ? 0 : min(1, (label.growth - 1) * 2) * Self.offeredHeight
    }

    /// What it holds, small in its corner.
    private var offered: some View {
        Text(held.map(\.mark).joined())
            .font(.caption2)
            .italic(key.isCall)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .foregroundStyle(.white.opacity(contrast == .increased ? 1 : 0.7))
            .padding(.top, 1)
            .padding(.trailing, 5)
            .allowsHitTesting(false)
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
