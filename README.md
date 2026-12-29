# Operand

A calculator for iPhone that writes maths the way you would on paper. Build
fractions, powers, integrals and matrices by touch. Tap a line's arrow and choose
what to do with it: solve it, differentiate it, factor it or plot it. Answers are
exact first; tap one for its decimal.

It is free and open source. It opens no network connection and collects nothing.
<!-- gate: scripts/check_no_network.sh --> <!-- gate: scripts/check_privacy.sh -->

There is no release yet. To use it, build it.

<p>
<img src="docs/pictures/worksheet.png" width="260" alt="A worksheet with x squared equals 4, its two solutions, and an integral of sin x from 0 to π, which is 2">
<img src="docs/pictures/tools.png" width="260" alt="x squared plus 3x selected, with a bubble of what can be done with it">
<img src="docs/pictures/graph.png" width="260" alt="The graph of x squared minus a, with its roots and lowest point marked, and a slider for a">
</p>

## What it does

- **Works with what you write.** Solve, differentiate, integrate, factor, expand and
  more: 18 operations, on expressions, equations and matrices.
  <!-- test: OperationsTests.theTableHoldsTheFirstOperationsEachOnceInOrder -->
- **Keeps a worksheet.** Change a line and every line that uses it follows. Any change
  can be undone, and it is all saved as you go.
  <!-- test: WorksheetTests.aChangeToADefinitionReachesEveryLineThatUsesItThroughOthers -->
  <!-- test: WorksheetStoreTests.aChangeIsSavedOnceNoNewerOneHasComeForTheDelayAndTheNextLaunchOpensIt -->
  <!-- test: AppUITests.undoAndRedoGoThroughTheHistoryAndTheKeypadFollows -->
- **Remembers names.** Write `a := 5` or `f(x) := x²`, and use it on the lines below.
  <!-- test: WorksheetTests.aDefinitionGivesItsNameAValueForTheLinesBelowIt -->
  <!-- test: WorksheetTests.aDefinedFunctionIsCalledOnTheLinesBelow -->
- **Says when it rounds.** A decimal that is not exact is marked ≈.
  <!-- test: WorksheetTests.aThirdIsExactThenApproximateAndAQuarterIsExactThenExact -->
- **Checks its answers.** A solution is put back into its equation, and an
  antiderivative is differentiated. If that does not confirm it, it is not shown.
  <!-- test: WorksheetTests.aSolutionOrAnAntiderivativeTheEngineDidNotCheckIsNotGiven -->
- **Draws graphs.** Plot curves, equations and inequalities in x and y. The graph marks
  a curve's roots and turning points and where two curves meet, and adds a slider for
  each value a curve uses.
  <!-- test: GraphTests.anEquationIsItsCurveWithNothingShadedAndItsStylesDash -->
  <!-- test: GraphTests.aRegionIsShadedOnItsSideAndItsEdgeIsDashedIfItIsNotInIt -->
  <!-- test: GraphTests.thePointsOfEveryCurveComeBeforeAnyExactFormAndSixCurvesAreMet -->
  <!-- test: AppUITests.theSlidersTakeWhatTheyNeedUpToTheirShareAndTheGraphHasTheRest -->
- **Speaks maths.** VoiceOver reads each line as you would say it.
  <!-- test: ExpressionCoreTests.eachRowIsSpokenAsTheTableSays -->

Some examples, each of which a test asks the app's own engine. A matrix is written
here row by row.
<!-- test: EngineInterfaceTests.everyExampleInTheReadmeIsOneTheEngineIsAsked -->
<!-- test: SymPyEngineTests.everyExampleGivesItsResult -->

| Write | Choose | Get |
| --- | --- | --- |
| `x⁶ − 1` | Factor | `(x − 1)(x + 1)(x² − x + 1)(x² + x + 1)` |
| `x² = 4` | Solve for x | `x = −2, x = 2` |
| `x sin(x)` | Differentiate by x | `x cos(x) + sin(x)` |
| `x²` | Integrate by x | `x³/3` |
| `sin(x)² + cos(x)²` | Simplify | `1` |
| `[[a, b], [c, d]]` | Determinant | `ad − bc` |
| `[[2, 1], [0, 2]]` | Eigenvalues | `2, 2` |

[docs/what-is-true-today.md](docs/what-is-true-today.md) has everything it does, and
ends with what it does badly.

## What it does not do yet

You cannot ask it in plain words, or through Siri or Shortcuts, and it does not show
its steps. It has no Python cells, tables, statistics, 3D graphs or geometry. It can
plot an inequality but not solve one. [docs/spec.md](docs/spec.md) says what is planned
and what of it is not built.

## What it needs

An iPhone with iOS 27.1 or later. It is designed for iPhone Duo. Its automatic tests
run in a simulator of a closed iPhone Duo, and nine of them in one of an iPhone 17. An
ordinary iPhone is used upright: the app does not turn as the phone does. On an
iPhone Duo it does. It is built for iPhone alone for now, iPhone Duo and ordinary
iPhones; iPad comes after those.
<!-- test: AppUITests.onlyTheScreensOfAnIPhoneDuoAreShapedToFoldEitherWayUp -->

To build it you need a Mac with Apple silicon and Xcode 27.1. The first build downloads
its engine, [SymPy](https://www.sympy.org) and the Python it runs in, and checks them
against `python.lock`.

## Building

```sh
make bootstrap
make build-app
```

Then open `App/Operand.xcodeproj` and run it. [CONTRIBUTING.md](CONTRIBUTING.md) says
how to make a change.

## Licence

Operand is licensed [AGPL-3.0-only](LICENSE). The licences of everything it
carries are in the app's menu, under Licences.
