# ADR 0005: Layout follows size classes and system containers, never a pose

- **Status:** Proposed. Accepted by the change that lands the Duo walk.
- **Date:** 2026-12-19
- **Depends on:** nothing
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

iPhone Duo has a compact outer display and a regular-width inner one, and
is used closed, open in either orientation, half folded on a desk, and half
folded like a book. It is tempting to draw a layout for each. The first
designs for this app did.

## Decision

**There is one layout. It reads the horizontal size class, and it places
its two regions with the system's arrangement container. It never asks
which pose the phone is in.**

- Compact width: the worksheet above the keypad.
- Regular width: the worksheet, with the graph at its left or above it when
  one is open, and the keypad. Above it, the two regions are an
  `ArrangementView` in its split style, so on a half-folded phone the system
  puts one each side of the fold. At its left, the graph ends where the
  division region the system reports begins, and the worksheet and the keypad
  start where it ends, flat or half folded: the system's container meets in
  the middle on a flat phone, which is not at the fold beside the strip.
- The toolbar is an ordinary toolbar. The system moves it to the right edge
  when the phone is closed or open in landscape.
- A control near the fold reads the active division regions and moves off
  them. Scrolling content does not move.
- The keypad is one table of keys in two arrangements, and the width it is
  given chooses between them: six rows of six, or from 580 points across four
  rows of nine. Both are the same keys with the same names and actions.

## Evidence and its scope

- Apple's guidance for the device says not to design a layout per pose and
  to adapt by size class, and its engineering talk shows the arrangement
  container and the reserved-region query used above.
  [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo),
  [Strike a pose with adaptive layouts on iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111463/).
- One shipped app's experience, [mmogr/ggchat](https://github.com/mmogr/ggchat)
  at `bac00bb`: it splits a picture editor with `ArrangementView` and
  `.arrangementViewStyle(.split)` (`Sources/GGChatUI/PictureEditor.swift`),
  and reads the fold with `reservedRegions(kind: .division)`
  (`Sources/GGChatUI/FoldAvoidance.swift`, line 13).
- The same repository records what cannot be tested: `simctl` cannot set
  the pose, so a walk runs only in the pose the simulator booted in and the
  half-open poses are looked at by hand (`docs/contributing.md`, line 303),
  and it fakes a fold with a launch argument for its walk
  (`FoldAvoidance.swift`, line 20).

The scope: guidance, and one other app. Nothing has been measured on this
app, and the keypad is a denser control than anything in that app.

## Kill criterion

The reading is the Duo walk, `make uitest-duo`, which asserts in each
arrangement it can reach, the faked fold included, that every key's frame
is clear of every active division region and inside the safe area; and the
hand check its issue lists for the poses no simulator reaches. The decision
is revisited for a pose when a key fails that assertion there and no
setting of the system container fixes it. The exception is then written
for that one pose, as an amendment here.
