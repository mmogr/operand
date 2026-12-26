# ADR 0012: Solve is one method with rows, and how often it refuses is measured

- **Status:** Proposed. It is accepted, or not, by the change that has the
  method answer an equation (issue #457).
- **Date:** 2026-12-26
- **Depends on:** [ADR 0002](0002-one-symbolic-engine-behind-one-interface.md),
  [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

Solve has a route for each kind of equation that was reported as refused or
answered wrongly: one for a root, one for a power to a fraction, one for
absolute values, and so on. Several are one method, each with its own limits.
So `eˣ = 5` is answered and `eˣ = a` refused, and each report mended has
added a route and left its neighbours.

Nothing said which equations solve is to cover, so nothing could say how far
it was from covering them. The tests ask for equations that were reported,
and all pass.

Some answers are wrong, and by rules a route cannot mend for the others. An
empty list from SymPy is taken for a proof that there is no solution, and a
piece is undone with no regard to what values it has.

## Decision

**Solve is one method: solve for the inner piece, then undo it by a row of a
table. It covers the class below, and how far it is from that is measured on
random equations of it.**

The method, for "every x at which a part is a value":

1. What is not x is taken off: a sum, a product, a whole power, a function.
2. What is left is read as a polynomial, or a quotient of two, in its
   *pieces*, the largest parts that hold x and are no sum, product or whole
   power. Where there is one, the equation is solved for it, and the piece is
   undone by its **row**: how it is undone, where it has a value, and what it
   never is. A piece inside another is the method again.
3. Where there are several, a **rewrite** makes them one, as `ln x + ln(x + 3)`
   is made one logarithm, or the equation is refused. A rewrite may add a
   solution and says how that one is told; one that can lose a solution is not
   in the table.
4. A solution is given where it is proved to be one, "no solution" where every
   candidate is proved to be none and the candidates are all there can be. What
   is not decided is refused.

It reads the equation as typed, not as SymPy builds it: SymPy builds
`√(x^(2/3))` as the cube root of x, and so 8 is given for `√(x^(2/3)) = 2` and
−8 is not.

### The class

R is a polynomial or a quotient of two, with numbers for its coefficients, or
other names. An equation of the class is one of these.

| | |
| --- | --- |
| R(x) = 0 | a polynomial or a quotient |
| R(g) = 0 | in one piece g = f(u), where u is a polynomial in x, or a piece itself, to a depth of three |
| S₁ · S₂ = 0 | a product of such equations, or what factors into one |
| what a rewrite makes one of these | sums of logarithms; powers of one base, or of two; two or three roots, or a root with x beside it; powers of one root; sums of absolute values; sinh, cosh and tanh with a power of e; sin, cos and tan of one u |

The functions f are the roots and powers to a fraction, a power of a number or
of e, a power to a name, ln and log, the absolute value, sin, cos, tan, cot,
sec and csc, sin⁻¹, cos⁻¹ and tan⁻¹, and sinh, cosh, tanh and their inverses.
`solving/draws.py` draws from this table, and is the class where the two
differ. An equation in sin, cos or tan with other names, as `sin x = a`, is
in it and comes last: its solutions have no end, and the encoded form holds no
family of them with a name in it yet.

**Outside it,** and refused:

- x both in a piece and outside it, where no rewrite joins them, as
  `x·eˣ = 1`;
- pieces joined by a rule that holds only for some x, as `ln(x²)` with `ln x`;
- solutions without end round what is not shown to be real, as those of
  `sin(√x) = 0`;
- a polynomial in a piece past the second degree whose coefficients are not
  fractions;
- a number that no working shows to be 0 or not, at the edge of a range or on
  a cut;
- the gamma function, erf, a Bessel function or a factorial of x, x under a
  sum, an integral or a limit, and inequalities.

The grammar draws some of these all the same, as what is inside a
piece and its coefficients fall out, so the share refused is not to come to 0.

### A miss is a row or a rewrite

An equation of the class that is refused is mended by a row or a rewrite, for
its whole kind, and never for that equation. **A new module on the path of
solve needs a reason, written in its change, why no row and no rewrite would
do.** Those known are families of solutions without end, their members with no
value, and a decimal proved to be a root.

### How it is measured

`make measure-solve` asks the bridge for equations a seed draws from the
grammar of the class, whose numbers are not chosen to come out well, and
judges each reply. `solving/forms.py` fills numbers into forms people write.
A route is written for such a form, so that figure is kept apart, and is not
what a change is steered by. A seed measures once: a change made with
its equations in sight is measured on another, and `solving/seeds.txt` lists
those used.

The judge has no code of the bridge's or of SymPy's. It finds the solutions
from the structure of the equation, taken apart in numbers of 50 digits, and
by a search that knows no structure, and holds each reply to them:

- **false**: a solution listed that is none, one left out with nothing said, a
  "no solution" where there is one, or a reply whose every solution holds at
  no numbers tried for the other names;
- **never**: a solution that is one of several and holds at no numbers tried;
- **others**: a reply that says there are others, which hides one left out,
  so how often it is said is counted;
- **refused**: any other sentence, and a request stopped at 10 s of the
  processor's time.

A change to how solve works is held to: no false answer on a seed not used
before; *never* no more than before; no kind refused more often; no more than
15 % more time, side by side; each saved reply the same, or the same answer
written another way, or read by hand; and no true "no solution" lost.

## What it costs

- The method cannot be steered by one reported equation at a time, and a
  report can wait for the row its kind needs.
- A sentence such as "no solution" is said less often at first: where today
  it is said without a proof, and is right, it is to be proved or refused.
- The measure takes a minute or two and no two seeds give one figure: on 400
  equations a share near one half moves by about 5 points either way from the
  draw alone, so a step of a point or two is seen side by side on one seed,
  or not at all.
- `make ci` gains the judge's tests and a short run of one seed
  (`make test-solve`). It is not the measure, which wants a new seed each
  time: it is to catch a change that makes solve refuse more, answer wrongly
  more often or lose a true "no solution", on one seed and the saved replies.

## Evidence and its scope

The engine as it was at `f4938911`, on a Mac that was doing other work, by
`make measure-solve SEED=<n> COUNT=300` for the seeds 21, 22 and 23, none of
them drawn from before. The three draws are 894 equations.

| kind | asked | refused | false |
| --- | --- | --- | --- |
| one piece | 123 | 30, 24 % | 0 |
| one in another | 123 | 81, 66 % | 0 |
| by a rewrite | 168 | 70, 42 % | 0 |
| a product | 78 | 29, 37 % | 0 |
| sin, cos, tan | 45 | 22, 49 % | 0 |
| one piece, with other names | 156 | 110, 71 % | 2 |
| by a rewrite, with other names | 123 | 108, 88 % | 1 |
| a product, with other names | 45 | 30, 67 % | 1 |
| sin, cos, tan, with other names | 33 | 31, 94 % | 0 |
| numbers alone | 538 | 232, 43 % | 0 |
| with other names | 356 | 279, 78 % | 4 |
| **all** | **894** | **511, 57 %** | **4** |

- By seed: 163 of 298, 172 of 298 and 176 of 298 refused; 1, 1 and 2 false.
- The sentence of the 511: cannot solve 435, could not check its answer 52,
  stopped at 10 s 22, could not do this 2. The bridge gives no other reason,
  so why it refused is known only by kind and by what the equation holds.
- Of the 4 false, 3 give a name through an inverse function at every value of
  it, as `sin⁻¹x = a` gives sin a (#421), and 1 leaves out a solution of a sum
  of logarithms where one is of a number below 0.
- *Never* 0 of 894 and *others* 0 of 894; every reply was judged, and every
  equation's structure was read. 8 more replies are false only where a name is
  a number that is not real, and are not counted.
- The replies took 473 s of the processor's time. The median was under a tenth
  of a second in each run, and 29 took over 5 s.
- The written forms, seed 21, 294 equations: 94 refused, 32 % (29 of 196 of
  numbers alone, 65 of 98 with other names), and 2 false, `sin⁻¹x = a` and
  `tan⁻¹x = a`.
- The 2,956 saved equations: 643 replies are refusals, 156 are false, 133 of
  them a "no solution" where there is one, and 431 are a true "no solution" or
  "no real solution".

The 46 % that issue #457 gives was of an earlier generator, which drew fewer
equations with other names, no sec, csc or cot, and no power to a name. The
figures here are the first of this one.

The judge is right on 94 replies known to be right or wrong, at the edges of
the ranges and on the cuts among them (`solving/tests/test_judge.py`). It is
blind where a solution lies outside what its structure and its search reach,
and it does not judge a gamma function, erf, or a number too long to hold: 4
of the 2,956 saved replies. The equations are drawn, and are not what people
type; nothing here was run on a phone.

## Kill criterion

The reading is `make measure-solve BESIDE=<a checkout of f4938911>`, on 300
equations or more of a seed not used before. The decision is wrong, and a
route for each kind is as good, if once the method answers equations of
numbers and those with other names

- the share refused is not below half of what that checkout refuses of the
  same equations; or
- a false answer comes of the method on two seeds one after the other, and no
  row or rewrite explains it; or
- `make measure-solve SET=saved` shows a true "no solution" lost that no row
  gives back.

It is also wrong, whatever the figures, if three misses in a row each needed a
module: then the rows are not where the work is.
