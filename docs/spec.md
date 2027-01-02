# What the app is

A calculator for iPhone that works the way a Casio ClassPad II does: maths is
written as maths, in two dimensions, by touching templates and slots, and
the answer is exact first. It is built for iPhone Duo, whose closed, open and
half-folded poses each suit a different kind of work, and it runs on any
iPhone. It is for iPhone alone for now, and for iPad once it is as it should
be on iPhone Duo and on ordinary iPhones
([ADR 0007](adr/0007-the-app-builds-with-xcode-27-1-for-ios-27-1.md)). It is
free and open source, it opens no network connection, and it collects nothing.

This file says what the app is to do. [what-is-true-today.md](what-is-true-today.md)
says what it does, claim by claim, each with the test that keeps it true. A
sentence moves from this file's future tense to that file when the change
that makes it true lands. What is not built says so here.

## Principles

1. **Power appears on selection.** A command is offered only when the thing
   it acts on is selected. Nothing is found by hunting through a menu of
   commands.
2. **Maths looks like maths.** Expressions are built from templates and
   slots. No command is typed as text: there is no `solve(…)` to spell.
3. **One live worksheet.** Lines, variables and graphs are one document that
   recalculates when a line above changes. There are no separate modes and
   no grid of apps.
4. **Exact first.** A result is exact where it can be. A decimal is asked
   for, or given where there is no exact form, and an approximate result is
   marked ≈.
5. **Never wait.** The interface opens at once and never blocks on the
   engine. A calculation that takes time shows that it is working and can be
   cancelled: a small ring that turns where the answer comes, with a stop square in
   it. A line is no taller while it waits. VoiceOver says what it waits for, and an
   engine that takes long to load is told of in words, once, over the lines.
6. **Trust over reach.** A missing answer is acceptable. A wrong one is not.
   A result the engine cannot check is not shown as an answer.

## Editor

- An expression is a tree. A template (fraction, power, root, integral, sum,
  product, limit, derivative, absolute value, brackets, matrix) is a node
  with slots, and an empty slot is drawn as a box.
- A tap puts the cursor in a slot. A double tap, a long press, or a second tap
  in the same place selects the node around it, a drag selects a run, and each
  further tap widens the selection by one level. The button at the end of the
  line selects all of it. The path from the selection to the root is shown
  beside the line, and a tap on a level selects that level.
- **The tools for a line** come in a bubble beside it: with a selection, what
  can be done with it, or why nothing can, its path, and "Delete" for a whole
  line; and with the cursor in an empty slot, what the slot is likely to hold.
  The empty slots of an integral, a derivative, a sum, a product and a limit
  are offered a variable or the usual limits, ∞ among them, and a limit's
  target that holds something is offered the raised − and + of its sides.
  The edits of a matrix do not come by themselves, as they would cover a line
  all the while it is filled in: with the cursor in a matrix the button shows
  them, and the whole line after them.
- The bubble is above the line being edited where there is room, and beneath it
  where there is not. It covers neither that line, but for the answer of one
  that leaves no room beside it, nor a key, nor the
  fold, moves with the line as the lines scroll, and leaves that line where it is
  as it comes or goes. The lines on its side make way for it while it is there, so
  the line before can be read where the screen has the room. The keys act over the
  selection while it is there, and a tap
  elsewhere puts it away with the selection. The likeliest tools come first, and
  where they do not all fit, a menu in the bubble has every one. VoiceOver reads it
  straight after the line.
- A template inserted over a selection wraps it: with `x + 1` selected, the
  fraction key makes it the numerator.
- The next-slot key moves through a template's slots in reading order, and
  leaves the template after its last slot.
- Backspace at the start of a slot removes the template and keeps what its
  slots held.
- An expression is read aloud as maths by VoiceOver.

## Keypad

The keypad has the same keys in every pose and on every device, in one of two
arrangements that go by the width it is given, never by the pose. It is rows of
keys and nothing else, so the lines have the rest of the room, and five tabs
choose its keys. Four rows of six are the same under every tab but `abc`: the
digits and the four operations, `x`, `y`, `=`, `:=`, `ans`, the decimal
point, backspace, the next-slot key and `EXE`. Twelve cells change with the
tab. They are two rows of six above the others, or, where the keypad is at
least 580 points across, four rows of three to the left of them, with a gap
between, so the keypad is four rows high and leaves the lines more room:

- `Basic`, where the keypad opens: fraction, power, square root, root, the
  brackets, absolute value, e to a power, ln, π, the degree mark and the
  comma;
- `Calc`: the definite and the indefinite integral, derivative, limit, sum,
  product, matrix, ∞, i, `!`, and `f(x)`, which types that at any place in a
  line, with the caret after it, or puts f around the selection. It always
  says f and is never dimmed. The last of the twelve cells has no key yet;
- `Trig`: the trigonometric and hyperbolic functions and their inverses;
- `More`: the other functions the engine takes, and the section divider. Its last
  two cells have no key;
- `abc`: the letters a to z in order across the keypad and θ beside shift,
  which turns them to A to Z and Θ for one letter. They take the place of the digits too, and of all but the
  last row, with backspace and the next-slot key where the digits have them.

A press held on `=` offers `<`, `>`, `≤` and `≥` in a row over it, and what the
finger lifts from is typed. `=` shows the four small at its top, and has an
action for each in VoiceOver. A quick press types `=`. A press held on `f(x)`
offers `g(x)` and `h(x)` in the same way, and has g and h at its top. One held
on `eˣ` offers e, which it has at its top.

The tabs, `Basic`, `Calc`, `Trig`, `More` and `abc`, are the system's tab bar.
A tab stays until another is chosen, and choosing one leaves the line, its
cursor and its selection as they are.

A letter is drawn in italic and a constant upright, on its key as in the
worksheet, so the letter e and the constant e are told apart where they are
typed. The key for eˣ types the constant, and there is no key for `exp`, which is the
same. A line that has it is read as before, and an answer has a power of e as the key
types it.

Every atom, template, constant and function that is meant to be typed has a
key, or is offered by one, and a test fails when one has none.

The keys, their tabs and their actions are one table in the source. The
keypad view draws that table and holds no key of its own.

## Maths

- **Select, then act.** With a node selected, the bubble beside the line shows the
  operations that apply to it as badges: "Solve for x" on an equation,
  "Solve for x and y" on a system, "Solve for matrix X (2 × 2)" where X stands for a matrix,
  "Determinant" and "Eigenvalues" on a square matrix, "Plot" on a whole line
  in one variable. A tap on a badge adds a new line holding the result; it
  never rewrites the line it acted on. Plot has no result, so it adds no
  line: it draws the line's curve.
- **The operation list** is one table: each operation's name, what it
  applies to, its arguments, the engine command it becomes, and a worked
  example. The badges, the help entries and the tests are all drawn from it.
  Plot is an entry of its own there, as it is no command of the engine.
- **First operations:** simplify, expand, factor, partial fractions, solve,
  differentiate, integrate, limit, sum, product, series, substitute,
  approximate; and on matrices, determinant, inverse, transpose, eigenvalues
  and row reduction.
- **Results.** A tap on a result turns it through its forms (exact, decimal,
  and others where they exist, such as a mixed number or a factored form).
  Solutions turn together: each that has a decimal to show is marked ≈, and
  each that stays as it is, as 2, i or √a does, keeps its =.
  A number that is as simple as it can be, as √2 or ln 2, shows its decimal at
  once, as its exact form is the line itself.
  There is no global exact or decimal switch.
- **Answers in cases.** An answer that holds only for some values of the letters shows
  its usual case, with where it holds in quiet words, and a button that opens the others.
  What several unknowns are is on one row, and another solution on the next. No answer is
  shown in part without saying so.
- **Angles** are radians. The degree key marks a number as degrees.
- **Whole numbers and fractions** are worked natively and at once, without
  the engine. Everything symbolic goes to the engine.
- **Checked results.** A solution is substituted back, and an antiderivative
  is differentiated and compared, before either is shown. A result that
  fails its check is not shown, and the line says so in a sentence.
- **Errors are sentences.** No engine trace reaches the screen.
- **Help** for an operation is its worked example, shown as the app would
  show it. The same example runs as a test. Help begins with how a function
  is defined and called, and how equations are solved together.
- **Licences** names Operand, its licence and where its source is, then each
  thing the app carries with its version, and shows the licence of each whole.

## The engine

One symbolic engine sits behind one interface. The engine loads in the
background after the interface is on screen, a request can be cancelled, and
a newer request for the same line supersedes an older one. The interface
carries expression trees in both directions; no user text is ever parsed by
the engine as code. See [ADR 0002](adr/0002-one-symbolic-engine-behind-one-interface.md)
and the [log of the engine trial](adr/log-0003.md).

## Worksheet

- A worksheet is an ordered list of lines in sections. A line holds an
  expression, the result, and, if a badge made it, the operation and the
  line it came from.
- `:=` defines a variable. A name has one definition in a section; a second
  is an error on its own line, and the first stands. A section divider
  starts the names afresh. `f(x) = x²` defines a function, called as
  `f(2)`, the first time a section says `f(x) = …`; after that, `f(x) = …` is
  an equation. Which it is is settled as the sign, or what stands left of it,
  is typed: it defines where the left side is a name and brackets that hold
  only names and no other line of the section, above or below, defines the
  name. Then it is kept, whatever becomes of the other lines. After `f(x)` the
  sign is drawn `=` whichever it means, as it is written by hand, so the line says
  which where an answer would be, in quiet words: "defines f" or "equation". `:=`
  typed there by its key defines and is drawn `=` too; anywhere else it is drawn
  as typed. A name before brackets is called if it is defined as a function,
  multiplied if it is defined as a value, and refused if it is neither. A
  parameter in its own definition, and a template's variable in its body, is
  a value there, and is refused before brackets where a function is spelt
  the same.
- `<`, `>`, `≤` and `≥` make a line an inequality, with one of them, or two that
  point the same way, as `1 < x ≤ 3`. It is shown
  as typed with no answer, and no operation takes one.
- A brace holds two to ten equations or inequalities that are to hold together, a
  row to each, and is a line of its own. It is shown as typed with no answer.
  One key puts it in, around the relation a line holds or on an empty line, and
  adds its rows; backspace takes a blank row away, and tools beside the line add and
  remove one. Solve takes one of equations alone, and picks its unknowns by one rule: a
  letter alone on the left of a row, one for each row; then x, y and z, while a row
  that holds one has no unknown of its own; then other letters, the first in each row with
  none of its own and then in order, until there are as many as rows. The tool says which
  they are, and others can be chosen. A letter with a value above is that number,
  and the line says so.
- A change to a line recalculates the lines that depend on it. A line whose
  inputs failed says which input, and shows no stale value.
- Undo and redo cover every change, and a slider drag is one step. Each puts the
  caret back where it was.
- A press held on backspace empties the line being edited, once, and leaves it.
  Backspace on an empty line removes it. "Delete", beside the line while the
  whole of it is selected, removes the line, with its curve and its slider. The
  only line under a divider takes the divider with it, and the last line left is
  kept, empty. "Clear worksheet" leaves one empty line, and asks first, saying
  how many lines go, as undo does not outlast the app being closed. Each is one
  step to undo. A worksheet with nothing in it says what can be typed, beside a
  button that opens Help, until something is typed.
- The Variables panel lists each section's names and values.
- A matrix is built by touch: a grid of slots, and tools beside the line that
  add and remove a row or a column.

## Graph

- "Plot" on a line, or a drag of the line onto the graph, plots it. A touch
  and hold lifts a line that is wholly selected and can be plotted, and a
  drop on the graph, or on the Graph button when the graph is hidden, does
  what "Plot" does. A drop anywhere else changes nothing. A line
  that can be plotted says an expression with a free name, `y = …`, or a
  function of one name, `f(x) = …`, once the names defined above it have their values. A line a
  badge made, and one that holds a derivative, an integral, a sum, a product
  or a limit, is plotted as its answer, when that is an expression; an
  answer that has lost its question's one name, as the derivative of 3x has,
  is a level line, and so is a derivative's answer with no name left, over the
  name it differentiates by. An antiderivative that was not checked is not plotted. "Plot"
  shows the graph if it is hidden, and ends the selection, so that the next
  tap places the caret and the next key adds to the line.
- A plotted line starts with its curve's mark, a length of it in its colour
  and dash; a tap on that takes the curve away. The mark stays while an edit
  leaves the line with no curve, crossed, and the line says why.
- The curve follows its line. An edit takes the old curve away at once. A
  change of a value the line uses leaves the curve drawn until it is sampled
  with the new one, so a slider does not make it flicker.
- The horizontal axis is x. When a curve is over another name, the axis is
  labelled with every name the curves are over.
- A curve is over a function's parameter, or over x if x is free in the
  line, otherwise t, otherwise θ, otherwise the last of its names in
  alphabetical order. "Plot" gives each other name with no definition the
  value 1, on a line of its own, in one step with the curve: above the first
  definition that uses it and that the line, or one below it, is worked out
  from, and otherwise straight above the line. It does so when it is tapped and never while a line is
  typed; a plotted line that has lost a value can be plotted again.
- "Plot" on a system of equations draws each row that is an equation in x and y,
  in a colour and a dash of its own, and marks the solutions "Solve" gives where the
  rows cross. It gives no letter of one a value. A row that is not drawn, and a system
  with a solution that is not marked, say why.
- "Plot" is not offered, and a plotted line says why, where a name it needs
  is x or y, is defined on a line below, is what the line differentiates or
  integrates by, or is one that, with a value, would cost another plotted line
  its curve or leave another line refused.
- Each name the plotted lines use whose definition is one plain number has a
  slider, one typed by hand included. The slider's value is that definition:
  moving it types the number again, as a short decimal, so every line that
  uses the name follows. One drag is one step to undo.
- The sliders are beneath the graph. They take two fifths of its height
  before they scroll, and part of a row then shows that there are more. Each shows its name, its value and the ends
  of its range, which are edited in place, and VoiceOver adjusts it.
- A slider goes from −10 to 10 until its range is changed, and the range is
  saved. A value typed outside it widens it, and a range that leaves the
  value outside moves the value to its nearer end.
- While a slider moves the curves are sampled at its newest value and values
  passed are skipped; a curve of an answer the engine gives, as a
  derivative's, follows once it rests. The lines stay where they are: the
  slider's own line has its number with as many decimal places as the
  slider's step has, and no answer beside it, and each other line that uses
  the name keeps the answer it had, dimmed. Each has its next one
  after it rests or the drag ends.
- Roots, turning points and intersections are marked. A marked point can be
  dragged back to the worksheet, where it becomes a line holding its exact
  coordinates when the engine can give them.
- A point is marked only where the engine proves there is one, so some can be
  missing. Each is a decimal at first, unless it is at a rational number, and
  takes its exact form once the engine has found one. A pole, a jump and a
  stretch along which a curve is level have none. Two curves that are the same
  along a stretch are said to be where the engine shows it, on the line of the
  later, from where to where, and have no point marked there.
- An equation in x and y that gives no height, as x² + y² = 4 or x = 3, is
  plotted where its two sides are equal, and an inequality in x and y shades
  where it holds. `y = x²`, and any other line with a height over one name,
  keeps that curve. Every name but x and y needs a value.
- Such a curve is not drawn where the sides only pass each other, as at a pole
  or a jump. While the window moves the last drawing moves with it, until a
  coarse one of the new window is ready, and a fine one is drawn once it rests.
  Where a fine one would be too close together to draw, the last drawing stays
  and the line says "This is too detailed to draw here. A closer view may show it." No points are
  marked on it.
- Its line has the curve's mark, and an inequality's a small filled square of its
  colour, with the edge dashed for < and > and solid for ≤ and ≥, as the region's
  is. The legend shows it as typed, over no name.
- The legend is beneath the graph's frame and covers none of it: each curve's
  mark and its line, after the name of the badge that made it if one did, in one
  row. There is none where the graph would keep less than two fifths of its
  space, or less than 140 points of height, a number that is a choice.
- Pan, pinch to zoom, and trace along a curve by touch.
- Curves are sampled through the engine, by functions its Python makes from
  the tree once for each request and calls for each point. See
  [ADR 0006](adr/0006-curves-are-sampled-natively.md), which is rejected.
- A curve is drawn over the real numbers. Where any part of the expression
  is imaginary it has no point, so (√x)² is blank at −4. An odd root of a
  negative number is its real root.
- The heights a curve is drawn from are floating-point numbers, and none is
  ever shown as a result.

## Layout

The layout follows two size classes and the system's own containers, never a
named pose. See [ADR 0005](adr/0005-layout-follows-size-classes-and-system-containers.md).
What that gives in each pose:

| Pose | What it is for | Picture |
| --- | --- | --- |
| Closed | A quick calculation with one hand | [closed.png](design/closed.png) |
| Open, portrait | A long worksheet, typed with two thumbs | [open-portrait.png](design/open-portrait.png) |
| Half folded on a desk | The worksheet, or the graph, on the upright half and the keypad on the flat half | [half-folded.png](design/half-folded.png) |
| Open, landscape | Worksheet and graph side by side | [open-landscape.png](design/open-landscape.png) |
| Open, portrait, later | A notebook with Python cells | [notebook.png](design/notebook.png) |

- The toolbar holds Graph, Variables, Undo and a menu with Clear worksheet, Help
  and Licences, and the system puts it where it puts every app's toolbar: along the
  right edge when the phone is closed or open in landscape, and across the top
  or bottom when it is open in portrait. It never covers the tabs. When the
  system shows something beside the camera, and so there is less room above
  them, Variables goes into the menu, then Graph, and Undo last, and each comes
  back once there is room. On its side a closed phone has room for the menu alone.
- The tab bar holds the keypad's tabs, and the system places it too: under the
  toolbar along the right edge when the phone is closed or open in landscape,
  and across the bottom when it is open in portrait. The worksheet is one view
  under every tab.
- The Graph button shows and hides the graph. In regular width the graph is
  at the left of the worksheet when the space is wider than tall, and above
  the lines otherwise, and the keypad stays. At the left it ends where the
  fold begins, and the lines and the keypad start where the fold ends, next
  to the tab bar, arranged as on the closed phone. In compact width it takes the keypad's
  place under the lines, so the lines can be seen while the graph shows, and the
  room that few lines leave over. A
  tap on a line to edit it, a drag or a long press that selects in it, or a
  tap on one of the keypad's tabs, the chosen one too,
  brings the keypad back, so the keypad is never out of reach of the line
  being edited, and a hold that lifts the line to plot it does not; the button then shows the graph again with its window as it
  was. The button, a tab and a line dropped on the graph each end a section's
  title that is being typed, which is kept as it was typed, so the system's
  keyboard is not left over the graph or the keypad.
- Nothing interactive sits on the fold. Scrolling content runs across it. With
  no graph on a phone opened in landscape, the gap in the keypad is on the
  fold, so the digits are in one place whether the graph shows or not.
- The same layout serves an ordinary iPhone (compact width). It is used upright:
  the app does not turn as the phone does, where on an iPhone Duo it does, closed
  and open. A layout for an ordinary iPhone on its side comes later. So does an
  iPad (regular width), which the same layout is to serve: the app is not built for
  iPad now.

The pictures are a guide to arrangement and look, not a pixel specification.
The look: graphite `#14161A` behind, amber `#FFB547` for the selection and
the one accent, Inter for the interface (not built: it is in the system's font)
and STIX Two for maths. The line
being edited is in a card with its answer in the accent, and a thin rule is
between the others.

## Intelligence

**Not built.**

All of it runs on the device, and the features are absent, without a
message, where the device has no model. A language model reads and words;
it never computes. See [ADR 0004](adr/0004-a-language-model-reads-and-never-computes.md).

- **Say what you want.** A request in plain words ("the area under this
  from 0 to 2") becomes an operation on the selection or a new expression.
  What was understood is shown as ordinary, editable maths before anything
  is worked out, and the engine works it out.
- **Siri and Shortcuts** can ask the app to calculate, solve and plot,
  through App Intents.
- **Explain the steps.** Where the engine can give the steps it took, each
  is shown as maths with a sentence beside it. The model words a step the
  engine gave; it never supplies one. Where the engine has no steps, the
  badge is not offered.

## After the first release

**Not built.** In this order:

1. **Python cells and the notebook layout.** A cell runs Python in the
   embedded interpreter, reads the worksheet's variables, and can be
   cancelled.
2. **Tables and statistics.** A table edited by touch, one- and
   two-variable statistics as badges on a column, regression, scatter plots,
   histograms and box plots, and the common distributions.
3. **3D graphs.** Surfaces `z = f(x, y)` and parametric surfaces, turned by
   touch, with sliders.
4. **Geometry.** Points, lines, circles and polygons built by touch, with
   tools offered on selection, exact measurements, and a link in both
   directions between an object and its equation.
5. **Check my working from a photo.** A photographed page becomes lines of
   maths, each shown beside the part of the photo it was read from; the
   engine checks each line against the one before and marks the first that
   does not follow. Built only if a reading trial passes.
6. **The outer display as a second view**, if the system allows an app to
   draw there while the phone is open.

## What it will not do

Separate modes or a grid of apps; a typed command language; BASIC; RPN; an
exam mode; accounts; a subscription; analytics; advertising; any AI that
runs off the device; a mirrored keypad.

## Modules

Dependencies run one way, down this list. A module imports only modules
above it. `scripts/check_boundaries.sh` holds each rule.

| Module | Holds | May import |
| --- | --- | --- |
| `ExpressionCore` | The tree, slots, cursor, selection, edits, exact arithmetic on whole numbers and fractions, the spoken form | Foundation only |
| `MathLayout` | A tree and font metrics in, positioned boxes out; hit testing | `ExpressionCore` |
| `Operations` | The operation list | `ExpressionCore` |
| `EngineInterface` | The engine protocol, a request, a result, the engine's state | `ExpressionCore`, `Operations` |
| `Worksheet` | Lines, sections, variables, recalculation, undo, the saved format | the four above |
| `WorksheetStore` | The saved worksheet's file: read at launch, saved as it changes, a file that cannot be opened kept aside | `Worksheet`, Foundation for the file, and `os` for a signpost |
| `Plotting` | Sampling through the engine, a curve by its heights or an equation in x and y by its places, the window, the steps of its grid and their labels, marked points | `ExpressionCore`, `EngineInterface` |
| `Intervals` | The signposted intervals, each of which a debug build also writes to the app's log | `os` only |
| `EngineHost` | The engine over an interpreter: requests in their encoded form, loading, cancelling and putting state back | `EngineInterface`, `Operations`, `ExpressionCore`, `Intervals`, and `os` for a lock |
| `SymPyEngine` | The embedded interpreter. The only module that links Python | `EngineHost` and above |
| `Intelligence` (not built) | Requests in words, steps in words. The only module that imports a model framework | `EngineInterface`, `Operations`, `ExpressionCore` |
| `Keypad` | The key table and the view that draws it | SwiftUI, `ExpressionCore`, `Operations` |
| `Editor` | The expression view, the cursor, selection by touch | SwiftUI, Core Text, `MathLayout` and above |
| `Graph` | The graph view, the window its gestures move, and when each curve is sampled | SwiftUI, Observation, `Plotting` and above, `Intervals`, and `os` for a signpost |
| `AppUI` | The worksheet view, the layout, the composition of everything | everything above |
| the app target | One Swift file with `@main` | SwiftUI, `AppUI`, `WorksheetStore`, and `Intervals` for a signpost |

The first six, `Plotting`, `Intervals`, `EngineHost` and `WorksheetStore` import no UI
framework, so they build and test from the command line. A module is added by
the change that first needs it, not before.

## One source of truth

| For | It is |
| --- | --- |
| What an expression is | `ExpressionCore`'s tree. The layout, the engine, the saved file and the spoken form are all derived from it |
| What can be done | The operation list. Badges, help, intents and tests are drawn from it |
| What can be typed | The key table |
| Where things go | One layout type in `AppUI` |
| How a tree crosses to the engine | One encoding, with one set of fixtures that both the Swift tests and the Python tests read |

## Speed

These are proposed marks. Each becomes a test or a named reading in the
issue that builds the thing it measures, and is confirmed or moved there
against the first measurement on a phone.

| What | Proposed mark |
| --- | --- |
| The worksheet is on screen and the keypad answers | Before the engine has loaded, at every launch |
| A key press draws | Within one frame |
| Whole-number and fraction arithmetic | Within one frame, with no engine |
| A slider drag redraws the curve | Every frame |
| A calculation still running | Shows a mark that cancels it after 300 ms, and moves no line |
| Cancel | The engine is free for the next request within 200 ms |

The marks for the engine itself are in the [log of the engine trial](adr/log-0003.md).
