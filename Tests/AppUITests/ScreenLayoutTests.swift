import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Keypad

/// The graph goes where the width class and the shape of the space say: in
/// the keypad's place in compact width, until a line is touched, and beside
/// or above the lines in regular width, with the keypad.
struct ScreenLayoutTests {
    static let tall = CGSize(width: 560, height: 780)
    static let wide = CGSize(width: 780, height: 560)

    @Test func inCompactWidthTheGraphTakesTheKeypadsPlaceUntilALineIsTouched() {
        for size in [Self.tall, Self.wide] {
            let layout = ScreenLayout(isRegular: false, width: size.width, height: size.height, showsGraph: true)
            #expect(layout == .linesOverGraph && !layout.showsKeypad && !layout.keepsGraphForEditing)
        }
    }

    @Test func inRegularWidthTheGraphIsBesideOrAboveTheLinesAndTheKeypadStays() {
        let beside = ScreenLayout(isRegular: true, width: Self.wide.width, height: Self.wide.height, showsGraph: true)
        let above = ScreenLayout(isRegular: true, width: Self.tall.width, height: Self.tall.height, showsGraph: true)
        #expect(beside == .besideGraph && above == .graphOverLines)
        for layout in [beside, above] { #expect(layout.showsKeypad && layout.keepsGraphForEditing) }
    }

    /// Opened upright, as the simulator lays it out while a title is typed: the
    /// keyboard's inset comes after the space is shorter.
    @Test func theSystemsKeyboardDoesNotTurnTheLayoutWhileATitleIsTyped() {
        for inset in [0.0, 350] {
            let height = ScreenLayout.height(shown: 470, inset: inset, full: 786)
            let layout = ScreenLayout(isRegular: true, width: 669, height: height, showsGraph: true)
            #expect(layout == .graphOverLines, "Turned with an inset of \(inset)")
        }
        #expect(ScreenLayout.height(shown: 435, inset: 34, full: nil) == 469, "A height from before the phone turned")
    }

    @Test func withNoGraphTheLinesAreAboveTheKeypad() {
        for isRegular in [false, true] {
            #expect(
                ScreenLayout(isRegular: isRegular, width: Self.wide.width, height: Self.wide.height, showsGraph: false)
                    == .linesOverKeypad)
        }
    }

    /// iPhone Duo opened upright, as the simulator lays it out: the space below
    /// the toolbar and above the tab bar, and the fold's region across it.
    @Test(arguments: [false, true])
    func openedUprightTheKeypadIsBelowTheFoldWithKeysTallEnough(_ showsGraph: Bool) {
        let space = CGRect(x: 0, y: 82, width: 669, height: 786)
        let fold = 455.5...495.5
        let layout = ScreenLayout(
            isRegular: true, width: space.width, height: space.height, showsGraph: showsGraph)
        let height = layout.keypadHeight(width: space.width, height: space.height)
        #expect(space.maxY - height > fold.upperBound)
        // Four rows, with a space around each.
        #expect((height - 5 * 6) / 4 >= 44)
        // The graph ends above the fold, with its sliders at its foot.
        #expect(space.minY + (space.height - height) * ScreenLayout.graphShareAbove < fold.lowerBound)
    }

    @Test func theKeypadTakesItsShareWhereItHasSixRowsAndNoMoreThanItNeedsWhereItHasFour() {
        for (layout, width, height, keypad) in [
            (ScreenLayout.linesOverKeypad, 382.0, 620.0, 330.34), (.besideGraph, 867, 611, 325.56),
            (.linesOverKeypad, 867, 611, 222), (.graphOverLines, 500, 800, 323.14), (.linesOverKeypad, 700, 300, 150),
        ] {
            #expect(abs(layout.keypadHeight(width: width, height: height) - keypad) < 0.01, "\(width)")
        }
    }

    /// The space of an iPhone SE, between its bars. The keys are 38.3 points tall there, and
    /// the lines have 238.
    @Test func onTheLowestScreenAKeyTakesATouchOfOver44PointsAndTheSignsAreAsLarge() {
        let (width, height) = (375.0, 510.0)
        let keypad = ScreenLayout.linesOverKeypad.keypadHeight(width: width, height: height)
        let key = CGSize(
            width: KeypadArrangement(width: width).columns(in: width).after,
            height: (keypad - 7 * KeypadView.spacing) / 6)
        let touch = KeyTouch().path(in: CGRect(origin: .zero, size: key)).boundingRect
        #expect(touch.width > 44 && touch.height > 44 && height - keypad > 238)
        // To where the next key's begins, and no further.
        #expect(touch.maxX == key.width + KeypadView.spacing / 2 && touch.maxY == key.height + KeypadView.spacing / 2)
        #expect(OfferedMarks.size(wanted: 13, on: key.height, isOverASign: true) == 13)
        let largest = OfferedMarks.size(wanted: 31, on: key.height, isOverASign: true)
        #expect(largest > 15, "They do not grow with the text")
        // Where the label is as tall as its room, the text does not make it smaller here.
        #expect(13...13.1 ~= OfferedMarks.size(wanted: 31, on: key.height, isOverASign: false))
        #expect(OfferedMarks.size(wanted: 31, on: 53, isOverASign: false) > 18)
    }

    @Test func aGraphInTheKeypadsPlaceHasWhatTheLinesLeaveAndNoLessThanTheKeypad() {
        for (lines, graph) in [(94.0, 426.0), (230, 290), (231, 290), (900, 290)] {
            #expect(ScreenLayout.graphHeight(over: 290, needing: lines, in: 520) == graph, "\(lines)")
        }
    }

    /// What two heights rounded to pixels differ by does not move the graph's edge.
    @MainActor @Test func theLinesNeedWhatIsBesidesTheirListAndNoPartOfAPixel() {
        let room = LinesRoom()
        room.take(lines: 93.7)
        for (points, needed) in [(0.4, 94.0), (0, 94), (45.3, 139), (45.8, 139), (44.7, 139), (0, 94)] {
            room.take(besides: points)
            #expect(room.needed == needed, "\(points)")
        }
    }

    /// The edge does not go up and down with a slider whose values are now a fraction,
    /// now whole, and is where the lines end once the finger is off it.
    @MainActor @Test func theLinesKeepTheMostRoomTheyHadWhileASliderIsDragged() {
        let room = LinesRoom()
        room.take(lines: 94)
        room.isSliding = true
        for (lines, needed) in [(94.0, 94.0), (120, 120), (94, 120), (131, 131), (94, 131)] {
            room.take(lines: lines)
            #expect(room.needed == needed, "\(lines)")
        }
        room.isSliding = false
        #expect(room.needed == 94)
        room.isSliding = true
        #expect(room.needed == 94, "The next drag begins with the room of the last")
    }

    /// iPhone Duo opened on its side, in the space beside its strip.
    @Test func openedOnItsSideTheGraphAndTheLinesMeetAtTheFold() {
        let (width, height, fold) = (867.0, 611.0, 455.5...495.5)
        let layout = ScreenLayout(isRegular: true, width: width, height: height, showsGraph: true)
        #expect(ScreenLayout.graphEnd(width: width, fold: fold) == fold.lowerBound)
        #expect(layout.keypadStart(width: width, fold: fold) == fold.upperBound)
        // Six rows as on the closed phone, with keys as tall as with no graph.
        #expect(KeypadArrangement(width: width - fold.upperBound) == .tall)
        #expect(layout.keypadHeight(width: width, height: height, fold: fold) == 330)
        #expect(ScreenLayout.linesOverKeypad.keypadHeight(width: width, height: height, fold: fold) == 222)
    }

    @Test func onlyAFoldThatCrossesFromTopToBottomPartsTheSides() {
        let size = CGSize(width: 867, height: 611)
        let upright = CGRect(x: 455.5, y: 0, width: 40, height: 611)
        let level = CGRect(x: 0, y: 455.5, width: 669, height: 40)
        #expect(Fold.across(size, frames: [upright]) == 455.5...495.5)
        #expect(Fold.across(CGSize(width: 669, height: 786), frames: [level]) == nil)
        #expect(Fold.across(size, frames: []) == nil)
        #expect(Fold.across(CGSize(width: 382, height: 620), frames: [upright]) == nil, "outside the space")
    }

    /// Each pane is where its layout says, read back by its colour, and the
    /// lines have the keypad's place where it is not drawn. A graph in that place is
    /// where it is in the whole height, though the system's keyboard has the foot of it.
    @MainActor @Test func eachPaneIsDrawnWhereItsLayoutPutsIt() throws {
        for (layout, covered, places) in [
            (ScreenLayout.linesOverKeypad, 0.0, [(10.0, 10.0, "lines"), (10, 30, "lines"), (10, 90, "keypad")]),
            (.linesOverKeypad, 30, [(10, 10, "lines"), (10, 90, "lines")]),
            (.linesOverGraph, 0, [(10, 10, "lines"), (10, 55, "graph"), (10, 90, "graph")]),
            (.linesOverGraph, 30, [(10, 10, "lines"), (10, 55, "lines"), (10, 90, "graph")]),
            (.besideGraph, 0, [(10, 10, "graph"), (10, 90, "graph"), (90, 10, "lines"), (90, 90, "keypad")]),
            (.besideGraph, 30, [(10, 10, "graph"), (10, 90, "graph"), (90, 10, "lines"), (90, 90, "lines")]),
            (.graphOverLines, 0, [(10, 10, "graph"), (10, 40, "lines"), (10, 90, "keypad")]),
            (.graphOverLines, 30, [(10, 10, "graph"), (10, 60, "lines"), (10, 90, "lines")]),
        ] {
            let size = CGSize(width: 100, height: 100)
            let panes = WorksheetPanes(layout: layout, size: size, fold: nil, covered: covered) {
                Color.red
            } keypad: {
                Color.green
            } graph: {
                Color.blue
            }
            let image = try #require(ImageRenderer(content: panes.frame(width: 100, height: 100)).cgImage)
            for (across, down, pane) in places {
                #expect(
                    try Self.pane(in: image, across: Int(across), down: Int(down)) == pane,
                    "\(layout) \(covered) \(down)")
            }
        }
    }

    /// Lines that need 20 points leave a graph in the keypad's place the rest, also
    /// under the system's keyboard, and a keypad there no more than it has.
    @MainActor @Test func fewLinesLeaveTheGraphMoreThanTheKeypadHas() throws {
        for (layout, covered, places) in [
            (ScreenLayout.linesOverGraph, 0.0, [(10, "lines"), (30, "graph"), (90, "graph")]),
            (.linesOverGraph, 30, [(10, "lines"), (30, "graph"), (90, "graph")]),
            (.linesOverKeypad, 0, [(10, "lines"), (30, "lines"), (90, "keypad")]),
        ] {
            let size = CGSize(width: 100, height: 100)
            let panes = WorksheetPanes(layout: layout, size: size, fold: nil, covered: covered, needed: 20) {
                Color.red
            } keypad: {
                Color.green
            } graph: {
                Color.blue
            }
            let image = try #require(ImageRenderer(content: panes.frame(width: 100, height: 100)).cgImage)
            for (down, pane) in places {
                #expect(try Self.pane(in: image, across: 10, down: down) == pane, "\(layout) \(covered) \(down)")
            }
        }
    }

    @MainActor @Test func theScreenRendersWithTheGraphShownAndHidden() {
        for showsGraph in [false, true] {
            let view = WorksheetView(
                session: Session(engine: ScriptedEngine()), showsGraph: showsGraph)
            #expect(ImageRenderer(content: view.frame(width: 390, height: 844)).cgImage != nil)
        }
    }

    /// Which pane's colour is at a place, the greatest of its three parts.
    static func pane(in image: CGImage, across: Int, down: Int) throws -> String? {
        let one = try #require(image.cropping(to: CGRect(x: across, y: down, width: 1, height: 1)))
        var parts = [UInt8](repeating: 0, count: 4)
        let context = try #require(
            CGContext(
                data: &parts, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return zip(parts, ["lines", "keypad", "graph"]).max { $0.0 < $1.0 }?.1
    }
}
