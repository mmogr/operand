import Keypad
import SwiftUI
import Worksheet

/// One slider: its name and value, then the slider between the two ends of
/// its range, each edited in place with the system's keyboard. Ends that are
/// no range say why beneath and leave the range as it was. In the largest
/// text sizes the slider has a row of its own.
///
/// The value keeps the room its longest takes, so the slider does not change
/// length as it moves. VoiceOver reads the value and adjusts it, each
/// adjustment a step to undo.
struct SliderRow: View {
    let session: Session
    let slider: Worksheet::Slider
    @State private var draft: RangeDraft
    @FocusState private var end: End?
    /// Whether a finger is on the slider.
    @State private var isHeld = false
    @Environment(\.dynamicTypeSize) private var textSize

    /// The ends of the range.
    private enum End { case lower, upper }

    init(session: Session, slider: Worksheet::Slider) {
        self.session = session
        self.slider = slider
        _draft = State(initialValue: RangeDraft(slider.range))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if textSize.isAccessibilitySize {
                HStack {
                    value
                    Spacer()
                    field(.lower)
                    Text("to").foregroundStyle(Quiet.words).accessibilityHidden(true)
                    field(.upper)
                }
                track
            } else {
                HStack(spacing: 8) {
                    value
                    field(.lower)
                    track
                    field(.upper)
                }
            }
            if let refusal = draft.refusal {
                Text(refusal.sentence).font(.callout).foregroundStyle(Quiet.words).padding(.bottom, 8)
            }
        }
        .onChange(of: slider.range) { _, range in draft = RangeDraft(range) }
        .onChange(of: end) { left, _ in
            if left != nil { takeRange() }
        }
        .onDisappear {
            if isHeld { session.endSliding() }
            // On a closed phone a tap on a line takes the graph away, and
            // this row with it before the end being typed is seen to be left.
            takeRange()
        }
        .accessibilityElement(children: .contain)
    }

    /// `a = 1.2`, with the room the longest value takes, but where the slider has a
    /// row of its own.
    private var value: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(slider.name.text).font(.system(.title3, design: .serif)).italic()
                // Wide enough for any letter, so the sliders start level.
                .frame(minWidth: 16, alignment: .leading)
            Text("=").foregroundStyle(Quiet.words)
            ZStack(alignment: .leading) {
                if !textSize.isAccessibilitySize {
                    ForEach(slider.range.longestToWrite, id: \.self) { Text($0.shown).hidden() }
                }
                Text(slider.value.shown)
            }
            .monospacedDigit()
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityHidden(true)
    }

    private var track: some View {
        SwiftUI::Slider(value: Binding(get: { slider.range.fraction(of: slider.value) }, set: { move(to: $0) })) {
            isHeld = $0
            if $0 {
                end = nil
                session.startSliding(slider.id)
            } else {
                // Once SwiftUI is done with the touch: until then it does not say
                // where a row is that the end of the slide made another height, and
                // the lines could not be kept in their places (`LinesInPlace`).
                Task { if !isHeld { session.endSliding() } }
            }
        }
        .tint(KeypadView.amber)
        .frame(minHeight: 44)
        .allowsHitTesting(session.canSlide(slider.id))
        // An element in place of the system slider's own, which keeps the
        // adjustments VoiceOver makes to itself.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(slider.name.text))
        .accessibilityValue(Text(slider.value.shown))
        .accessibilityAdjustableAction { direction in
            session.set(slider.id, to: slider.range.adjusted(slider.value, upward: direction == .increment))
        }
    }

    /// The slider is `fraction` of the way along: under the finger, or, with
    /// no finger on it, as something other than a touch has put it.
    private func move(to fraction: Double) {
        let value = slider.range.number(at: fraction)
        if isHeld { session.drag(slider.id, to: value) } else { session.set(slider.id, to: value) }
    }

    /// One end of the range, taken once Return is pressed, it is left, or the
    /// graph goes.
    private func field(_ which: End) -> some View {
        TextField("", text: which == .lower ? $draft.lower : $draft.upper)
            .textFieldStyle(.plain)
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(Quiet.words)
            .multilineTextAlignment(which == .lower ? .trailing : .leading)
            .fixedSize()
            .frame(minWidth: 32, minHeight: 44, alignment: which == .lower ? .trailing : .leading)
            .contentShape(Rectangle())
            .focused($end, equals: which)
            .onTapGesture { end = which }
            .onSubmit { takeRange() }
            .autocorrectionDisabled()
            #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                .submitLabel(.done)
            #endif
            .accessibilityLabel(Text("\(which == .lower ? "Least" : "Greatest") value of \(slider.name.text)"))
    }

    private func takeRange() {
        guard let range = draft.taken(over: slider.range) else { return }
        session.setRange(range, of: slider.id)
    }
}
