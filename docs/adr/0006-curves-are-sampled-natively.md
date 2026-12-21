# ADR 0006: Curves are sampled natively, in floating point

- **Status:** Rejected, on 2026-12-21, by its own kill criterion; see [Rejection](#rejection).
- **Date:** 2026-12-19
- **Depends on:** [ADR 0002](0002-one-symbolic-engine-behind-one-interface.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

A slider drag is to redraw the curve every frame. A curve is hundreds to
thousands of samples, and at 120 frames a second a frame is 8.3 ms. Each
sample taken through the engine crosses into the interpreter. Whether a
thousand of them fit in a frame is not known.

A second evaluator is a second thing that can be wrong, which is what
[ADR 0002](0002-one-symbolic-engine-behind-one-interface.md) exists to
avoid for results.

## Decision

**`ExpressionCore` evaluates a tree to a `Double`, and `Plotting` samples
curves with it. Nothing it produces is shown as a result.**

- The evaluator covers arithmetic, powers, roots, and the elementary
  functions. A tree it cannot evaluate is sampled through the engine
  instead, and the graph says the curve is drawn slowly.
- A coordinate shown to a person (a root, a turning point, an
  intersection, a traced point dragged to the worksheet) comes from the
  engine. The evaluator only finds where to ask.
- `EvaluatorAgreementTests` evaluates every numeric fixture natively and
  through the engine at fixed points, and fails on any pair that differs by
  more than a stated tolerance.

## Evidence and its scope

None yet. The frame budget above is arithmetic, not a measurement.

## Kill criterion

Two readings:

1. The engine trial ([log-0003.md](log-0003.md)) gains one row: the time
   for the engine to sample 1,000 points of `sin(a·x)`, warm, on iPhone
   Duo, from `make engine-trial`. If that is under 4 ms, half a frame, the
   native evaluator is not built and this ADR is rejected.
2. Once built: the count of disagreeing pairs `EvaluatorAgreementTests`
   prints, out of the pairs it ran. A disagreement the evaluator cannot be
   made to match removes that function from the evaluator.

## Rejection

On 2026-12-21, on an iPhone Duo on iOS 27.3, `make engine-trial` read the
row the kill criterion names ([log-0003.md](log-0003.md), the entry of that
date): 1,000 points of `sin(a·x)`, warm, took 0.07 ms through a function
SymPy's `lambdify` writes once for a tree, against 4 ms. Writing that
function took 5.36 ms the first time and 0.40 ms after. Having SymPy evaluate
the tree at each point took 12.04 ms, and would not have met the 4 ms.

So the native floating-point evaluator is not built, and
`EvaluatorAgreementTests` with it. Curves are sampled through the engine, by
a function it writes once for each tree. The text above is kept as the
record of what was proposed.

What the rejection leaves open, as readings to take when plotting is built:

- the frame time of a redraw during a slider drag, on the phone;
- what a redraw does while a calculation is running, since the engine has
  one thread;
- what the written function does at a point outside the function's domain;
- which trees `lambdify` cannot write a function for with Python's `math`
  module.
