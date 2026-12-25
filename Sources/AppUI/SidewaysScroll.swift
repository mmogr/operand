import Editor
import SwiftUI

/// What may be wider than its row: as wide as it needs to be up to the row's
/// width, and past that it scrolls sideways. It fades out at each edge it
/// runs past, which says that there is more. `content` is given whether it
/// is too wide, as a drag along it then scrolls it.
///
/// A caret in it is kept in sight, clear of the fade: when the caret moves, or
/// the row or what is in it has another width, it scrolls as little as shows
/// the caret, and not at all where the caret shows. A line scrolled along by
/// hand stays there until then.
///
/// What the content draws outside its frame, as the outline of a selection, is
/// whole for up to `outset` points on every side, and takes no room of its own.
struct SidewaysScroll<Content: View>: View {
    var outset = 0.0
    @ViewBuilder let content: (Bool) -> Content
    @State private var hidden = Hidden(leading: false, trailing: false)
    #if os(iOS)
        @State private var position = ScrollPosition()
        @State private var seen = Seen()
    #endif

    /// The edges the content runs past.
    struct Hidden: Equatable {
        let leading: Bool
        let trailing: Bool

        /// The edges `extent` has something out of sight at. Half a point is
        /// not worth a fade.
        init(_ extent: ScrolledExtent) {
            self.init(leading: extent.offset > 0.5, trailing: extent.width - extent.offset - extent.shown > 0.5)
        }

        init(leading: Bool, trailing: Bool) {
            (self.leading, self.trailing) = (leading, trailing)
        }

        var isAny: Bool { leading || trailing }
    }

    /// How far in from an edge the content fades.
    static var fade: Double { 24 }

    var body: some View {
        // A scroll view alone takes all the width it is offered, and what is
        // beside or under it there would get no touch.
        NoWiderThanItsContent { scroll }.padding(-outset)
    }

    private var scroll: some View {
        ScrollView(.horizontal, showsIndicators: false) { content(hidden.isAny).padding(outset) }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            #if os(iOS)
                .scrollPosition($position)
                .onScrollGeometryChange(for: ScrolledExtent.self) { scroll in
                    ScrolledExtent(
                        offset: scroll.contentOffset.x + scroll.contentInsets.leading, width: scroll.contentSize.width,
                        shown: scroll.containerSize.width)
                } action: { _, now in
                    let was = seen.extent
                    seen.extent = now
                    hidden = Hidden(now)
                    // There is none before the first, which can come after the
                    // caret's place, as when the app opens on a wide line.
                    if was?.width != now.width || was?.shown != now.shown { showCaret() }
                }
                .onPreferenceChange(CaretPlace.self) { caret in
                    seen.caret = caret.map { $0 + outset }
                    showCaret()
                }
            #endif
            .mask {
                HStack(spacing: 0) {
                    edge(isHidden: hidden.leading, from: .leading)
                    Rectangle()
                    edge(isHidden: hidden.trailing, from: .trailing)
                }
            }
    }

    #if os(iOS)
        /// What is scrolled and where its caret is. No view reads it as it is
        /// drawn, so a finger that scrolls does not draw the content again.
        @MainActor private final class Seen {
            var extent: ScrolledExtent?
            var caret: Double?
        }

        private func showCaret() {
            guard let caret = seen.caret, let offset = seen.extent?.offset(showing: caret, by: Self.fade) else {
                return
            }
            position.scrollTo(x: offset)
        }
    #endif

    @ViewBuilder private func edge(isHidden: Bool, from edge: UnitPoint) -> some View {
        if isHidden {
            LinearGradient(
                colors: [.clear, .black], startPoint: edge, endPoint: edge == .leading ? .trailing : .leading
            )
            .frame(width: Self.fade)
        }
    }
}

/// Its one view as wide as it would like to be, up to the width there is.
struct NoWiderThanItsContent: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let ideal = view.sizeThatFits(.unspecified)
        guard let width = proposal.width, width < ideal.width else { return ideal }
        return view.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// How much of what scrolls sideways is in sight: `shown` points from
/// `offset`, of `width`.
struct ScrolledExtent: Equatable {
    let offset: Double
    let width: Double
    let shown: Double

    /// The offset nearest this one that has `place` in sight and `margin`
    /// points at each side of it, as far as what scrolls goes, or `nil` where
    /// this one has.
    func offset(showing place: Double, by margin: Double) -> Double? {
        let start = max(0, place - margin)
        let end = min(width, place + margin)
        if start < offset { return start }
        return end > offset + shown ? end - shown : nil
    }
}
