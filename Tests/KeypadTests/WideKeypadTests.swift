import SwiftUI
import Testing

@testable import Keypad

/// The keypad drawn at the widths an opened iPhone Duo gives it, in a window
/// that is not shown, and pressed as VoiceOver presses.
@MainActor
struct WideKeypadTests {
    /// The fold of an iPhone Duo opened on its side, across the 867 points
    /// beside its strip.
    nonisolated static let fold = 455.5...495.5

    @Test func theTabsKeysAreDrawnLeftOfTheDigitsAndBothTypeInOneLine() async throws {
        let keypad = try await Drawn(KeypadFace(), width: 669, height: 222)
        #expect(keypad.keys.count == 35 && keypad.keys.allSatisfy { $0.frame.width >= 44 && $0.frame.height >= 44 })
        let changing = keypad.keys.filter { $0.key.place.part == .tab(.basic) }
        let fixed = keypad.keys.filter { $0.key.place.part != .tab(.basic) }
        #expect(changing.count == 12)
        let end = try #require(changing.map(\.frame.maxX).max())
        let start = try #require(fixed.map(\.frame.minX).min())
        #expect(start - end > KeypadView.spacing, "a gap wider than between two keys")

        let pressed = try ["7", "fraction", "2"].map { name in
            try #require(keypad.keys.first { $0.key.name == name })
        }
        for key in pressed { #expect(key.element.accessibilityPerformPress?() == true) }
        #expect(keypad.sent.actions == pressed.map(\.key.action))
    }

    /// The row over `=` is moved in from the keypad's edge, over the four keys
    /// at the end of the row above.
    @Test(arguments: [nil, Self.fold])
    func whatEqualsOffersIsOverTheLastFourKeysOfTheRowAbove(_ fold: ClosedRange<Double>?) async throws {
        let width = fold == nil ? 669.0 : 867
        let keypad = try await Drawn(KeypadFace(), width: width, height: 222, fold: fold)
        func frame(_ name: String) throws -> CGRect { try #require(keypad.keys.first { $0.key.name == name }).frame }
        let equals = try #require(keypad.keys.first { $0.key.name == "equals" })
        let row = HeldRow(
            KeyTable.held(on: equals.key).count, over: equals.frame,
            within: CGRect(x: 0, y: 0, width: width, height: 222))
        #expect(equals.key.place.wide.row > 0)
        let (first, last) = (try frame("6"), try frame("next slot"))
        #expect(abs(row.frame.minX - first.minX) <= 1 && abs(row.frame.maxX - last.maxX) <= 1)
        #expect(row.frame.minX >= fold?.upperBound ?? 0)
    }

    @Test(arguments: KeypadViewTests.faces)
    func openedOnItsSideNoKeyIsOnTheFold(_ face: KeypadFace) async throws {
        let keypad = try await Drawn(face, width: 867, height: 222, fold: Self.fold)
        for (key, frame) in keypad.keys.map({ ($0.key, $0.frame) }) {
            #expect(frame.maxX <= Self.fold.lowerBound || frame.minX >= Self.fold.upperBound, "\(key.name)")
            #expect(frame.width >= 44 && frame.height >= 44, "\(key.name)")
        }
    }

    /// The keypad is no taller than its rows of keys and the space around each, so
    /// at its height every key is 48 points tall, and none of it is anything else.
    @Test(arguments: [382.0, 669])
    func theKeypadsHeightIsThatOfItsKeys(_ width: Double) async throws {
        let height = KeypadArrangement(width: width).height
        let frames = try await Drawn(KeypadFace(), width: width, height: height).keys.map(\.frame)
        #expect(frames.allSatisfy { abs($0.height - 48) <= 0.5 })
        let (foot, top) = (try #require(frames.map(\.minY).min()), try #require(frames.map(\.maxY).max()))
        #expect(abs(foot - KeypadView.spacing) <= 0.5 && abs(top - (height - KeypadView.spacing)) <= 0.5)
    }

    /// The tab Calc has a cell with no key and More two, and each of their keys is where
    /// Basic's is in the same cell, and as large.
    @Test(arguments: [382.0, 669], [(KeypadTab.calculus, 1), (.more, 2)])
    func aCellWithNoKeyMovesNoOtherKey(_ width: Double, _ tab: (tab: KeypadTab, empty: Int)) async throws {
        let arrangement = KeypadArrangement(width: width)
        let basic = try await Drawn(KeypadFace(), width: width, height: arrangement.height)
        let other = try await Drawn(KeypadFace(tab: tab.tab), width: width, height: arrangement.height)
        let columns = other.keys.map(\.key.place.width).reduce(0, +)
        #expect(columns == basic.keys.map(\.key.place.width).reduce(0, +) - tab.empty)
        for (key, frame) in other.keys.map({ ($0.key, $0.frame) }) where key.place.width == 1 {
            let other = try #require(
                basic.keys.first { $0.key.place.cell(in: arrangement) == key.place.cell(in: arrangement) }
            ).frame
            #expect(abs(other.minX - frame.minX) <= 0.5 && abs(other.maxX - frame.maxX) <= 0.5, "\(key.name)")
            #expect(abs(other.minY - frame.minY) <= 0.5 && abs(other.maxY - frame.maxY) <= 0.5, "\(key.name)")
        }
    }

    /// The keypad beside the graph begins where the fold ends.
    @Test func theDigitsAreInOnePlaceWithTheGraphAndWithout() async throws {
        let alone = try await Drawn(KeypadFace(), width: 867, height: 222, fold: Self.fold)
        let beside = try await Drawn(KeypadFace(), width: 867 - Self.fold.upperBound, height: 330)
        let fixed = alone.keys.filter { $0.key.place.part != .tab(.basic) }
        #expect(fixed.count == 23)
        for (key, frame) in fixed.map({ ($0.key, $0.frame) }) {
            let other = try #require(beside.keys.first { $0.key == key }).frame
            let moved = other.offsetBy(dx: Self.fold.upperBound, dy: 0)
            #expect(abs(moved.minX - frame.minX) <= 1 && abs(moved.maxX - frame.maxX) <= 1, "\(key.name)")
            #expect(abs(moved.minY - frame.minY) <= 1 && abs(moved.maxY - frame.maxY) <= 1, "\(key.name)")
        }
    }
}

/// A keypad in a window that is not shown, with where each key is, up from the
/// foot of the keypad, and what presses of them send. A key's edges are rounded to a
/// display's pixels, two keys' edges in one place not always alike, so it is laid out
/// with two pixels to a point, whatever the Mac's display has: with one, two edges
/// can be a whole point apart.
@MainActor
private struct Drawn {
    final class Sent {
        var actions: [KeyAction] = []
    }
    /// A key as it is drawn.
    struct Place {
        let key: Key
        let frame: CGRect
        let element: AnyObject
    }
    let sent = Sent()
    let keys: [Place]
    private let window: NSWindow

    init(_ face: KeypadFace, width: Double, height: Double, fold: ClosedRange<Double>? = nil) async throws {
        let sent = sent
        let keypad = KeypadView(face: face, fold: fold) { sent.actions.append($0) }
        let host = NSHostingView(rootView: keypad.environment(\.displayScale, 2))
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        let shown = KeypadViewTests.keys(face, KeypadArrangement(width: width))
        var elements: [String: AnyObject] = [:]
        for _ in 0..<100 where elements.count < shown.count {
            // SwiftUI makes the elements only once something reads the screen,
            // as this says to it, each time as another test may say it no
            // longer does. The Swift name of the method is deprecated.
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
            )
            for element in Self.elements(under: host) {
                if let name = element.accessibilityLabel?() { elements[name] = element }
            }
            if elements.count < shown.count { try await Task.sleep(for: .milliseconds(20)) }
        }
        let corner = window.frame.origin
        keys = try shown.map { key in
            let element = try #require(elements[key.name], "\(key.name)")
            let frame = try #require(element.accessibilityFrame?(), "\(key.name)")
            return Place(key: key, frame: frame.offsetBy(dx: -corner.x, dy: -corner.y), element: element)
        }
    }

    /// Every element beneath `view` that a reader of the screen is told of.
    private static func elements(under view: AnyObject) -> [AnyObject] {
        let children = (view.accessibilityChildren?() ?? []).map { $0 as AnyObject }
        return children + children.flatMap { elements(under: $0) }
    }
}
