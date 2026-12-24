import SwiftUI
import TestSupport
import Testing

@testable import AppUI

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
        // The context row and four rows, with a space around each.
        #expect((height - 6 * 6) / 5 >= 44)
        // The graph ends above the fold, with its sliders at its foot.
        #expect(space.minY + (space.height - height) * ScreenLayout.graphShareAbove < fold.lowerBound)
    }

    @Test func theKeypadTakesItsShareWhereItHasSixRowsAndNoMoreThanItNeedsWhereItHasFour() {
        for (layout, width, height, keypad) in [
            (ScreenLayout.linesOverKeypad, 382.0, 620.0, 384.4), (.besideGraph, 867, 611, 378.82),
            (.linesOverKeypad, 867, 611, 276), (.graphOverLines, 500, 800, 376), (.linesOverKeypad, 700, 300, 186),
        ] {
            #expect(abs(layout.keypadHeight(width: width, height: height) - keypad) < 0.01, "\(width)")
        }
    }

    /// Each pane is where its layout says, read back by its colour.
    @MainActor @Test func eachPaneIsDrawnWhereItsLayoutPutsIt() throws {
        for (layout, places) in [
            (ScreenLayout.linesOverKeypad, [(10.0, 10.0, "lines"), (10, 90, "keypad")]),
            (.linesOverGraph, [(10, 10, "lines"), (10, 90, "graph")]),
            (.besideGraph, [(10, 10, "lines"), (10, 90, "keypad"), (90, 10, "graph"), (90, 90, "graph")]),
            (.graphOverLines, [(10, 10, "graph"), (10, 40, "lines"), (10, 90, "keypad")]),
        ] {
            let panes = WorksheetPanes(layout: layout, size: CGSize(width: 100, height: 100)) {
                Color.red
            } keypad: {
                Color.green
            } graph: {
                Color.blue
            }
            let image = try #require(ImageRenderer(content: panes.frame(width: 100, height: 100)).cgImage)
            for (across, down, pane) in places {
                #expect(try Self.pane(in: image, across: Int(across), down: Int(down)) == pane, "\(layout) \(down)")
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
