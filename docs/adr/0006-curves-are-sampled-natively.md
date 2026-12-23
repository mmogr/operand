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

## Amendment, 2026-12-23: how the engine samples

The engine does not use `lambdify`, which writes Python and runs it:
`scripts/check_bridge.sh` refuses it, and still does. `bridge/sample.py`
makes one Python function for each node of the tree instead, from a fixed
table, and calls the outermost for each point. It makes them once for each
request, and keeps nothing between requests, so a cancel leaves nothing half
done and a slider's new value needs nothing dropped. The table is held to
SymPy's own values at fixed points, and a head it leaves out, as a sum or a
limit, is said to be one the engine cannot draw.

It needs Python's `math` module, which the check now allows in that file
alone.

Read on an Apple M4 Max with nothing measured on a phone:

| Reading | `sin(a·x)` | (x³−3x+1)/(x²+1)·e^(−x²/4)·sin 3x |
| --- | --- | --- |
| Making the functions | 0.002 ms | 0.01 ms |
| Calling them for 1,000 points | 0.11 ms | 0.92 ms |
| The bridge's whole reply, its numbers read and written as text | 0.59 ms | 1.68 ms |
| Asked for and given back in the app, a debug build in a simulator | 1.9 to 3.0 ms | 3.2 to 4.5 ms |

The first three are medians of 51 from the interpreter the app embeds, run as
a process of its own. The last is the range of 13 runs' medians of 50, warm,
on that Mac busy with other work; `make test-engine` prints it at each run.
Whether 1,000 points take less than the 4 ms above on an iPhone Duo is not
known.

The most a curve asks for in one window is 2,000 points in 13 calls, each with
a turn of its own in the engine's queue. For `sin(a·x)` that took a median of
5.9 to 7.0 ms over nine runs, read as the last row was. A line that wants a
result goes ahead of the calls still waiting, and waits for the one running,
which is left to end. The slowest found that the engine accepts took about
200 ms: a sum of 499 terms of cosh x, or of x!, at 2,000 points from x = 1000.
That is a median of 9, read as the first three rows were, of each function in
the table; a slower one may exist. Stopping a call instead would have the
engine's state put back, which takes 9 ms (`restore` in `bridge/state.py`, a
median of 9 read the same way) and empties SymPy's caches.

Of what the rejection left open, a point outside the function's domain has no
height, and which trees cannot be sampled is the table's to say. The frame
time of a drag on the phone is still to be read.

## Amendment, 2026-12-23: how marked points are found

A height is never shown, so a marked point's coordinates are not taken from
the samples. The samples say only where to look, and `bridge/points.py` proves
what is there from bounds on the expression, its slope and its second
derivative over a span (`bridge/bounds.py`). It looks in doubles, and settles
each point in 50 digits. It leaves out what it cannot prove.

A request stops after a set amount of work, so that a line waits for a request
for points no longer than for one for heights. In one run on an Apple M4 Max,
in the interpreter the app embeds as a process of its own, each a median of 9:

| Request | Time |
| --- | --- |
| x² − 2, in 6 places | 3 ms |
| (100000x − 99991)(1 + (x^999)^999), in 1 place | 6 ms |
| (x³−3x+1)/(x²+1)·e^(−x²/4)·sin 3x, as far as one request goes | 62 ms |
| cos(5π/x²) from −10 to 10, in 5 places | 91 ms |
| The slowest found: −x^4.08/(14660x²)·cos(6/x) from −10 to 10, in 5 places | 126 ms |
| Heights of 499 terms of cosh x at 2,000 points, for comparison | 209 ms |

A second run gave the same to within 5 ms. The slowest is of 20,000 expressions
drawn at random, with nested powers, long products and decimals of up to 900
places among them; a slower one may exist. Read later in processor time, while
that Mac was busy, sin(e/x) from −3.1 to 3.3 in 6 places took about a fifth
longer than it. None of it is measured on a phone.

Work is counted before it is done, by what is written, so a number may not
grow past that count as it is worked out. Before each step of an exact working
the bits of what it would come to are bounded: 4,000 where all is rational, and
600 elsewhere, as SymPy looks for the factors of what is under a root. Past
that a point is not proved exactly. Without the bound the second row took more
than 150 seconds.

A request for points does not let SymPy look for the minimal polynomial of a
number, which has no bound of time and which SymPy does for the sign of any
number that rounding does not tell from 0. It was let at first, and
∛(1/(x − √7)) − 1/∛(x − √7), which is 0 wherever it has a value, took 0.6 s of
processor time from −5 to 5, 3.4 s with fifth roots, and was stopped at 14 s
with seventh roots. `bridge/zero.py` works the number out to as many digits as
it takes to tell it from any of its kind that is not 0, and takes one of more
than 2,000 binary digits as not shown. The three then took 54, 55 and 53 ms,
each a median of 9, in the same interpreter on the same Mac while it was busy.
Each value of an exact working is told to be 0 or not before it is worked with.
A part of a sum may still be 0 and not told, as in 1 + A − A with one A written
another way, and SymPy asks for the sign of such a part in places that turn on
an order it shuffles in each process. So the search itself is refused while a
request for points runs (`bridge/searches.py`), SymPy takes that sign for one
that is not known, and what it did not learn for that is forgotten after.
Requests for exact forms, which give way to a line and have a limit of time,
may search.

A point is given as a decimal at once, unless it is at a rational number, and
its exact form is asked for after, when nothing else wants the engine
(`bridge/solved.py`). That request runs solve, whose time has no bound, so it
is stopped for a line or a curve, and asked again once those have been quiet
for a quarter of a second. It has three tries in all, and is given up after ten
seconds of the engine in any one. The three are choices and not measured
limits. One stopped three times is asked for again when the curve is next
marked, and one out of time is not, while the expression is the same.

Where two curves meet is where their difference is 0 (`bridge/meets.py`), so it
rests on the same proof. That two are the same along a stretch is either plain
from how they are written, which is counted as work in each place as it is come
to, so the first is always looked in, or is SymPy's to simplify, which goes with
the exact forms and gives way as they do. SymPy reads a power over the complex
numbers and the app over the real ones, so it is asked only where the sign of
what is under each odd root, and under each power of an exponent that is not a
known fraction, is shown all over the stretch. It was asked without that at
first, and said √(x^(2/3)) and ∛x to be the same from −1 to 16.5.
