# ADR 0012: Solve is one method with rows, and how often it refuses is measured

- **Status:** Proposed. It is accepted only by the change that takes out the
  last of the routes it replaces, which are named below (issue #457).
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
   candidate is proved to be none and the candidates are all there can be, or
   the sides are never equal by the sign of what they differ by. What is not
   decided is refused, and an empty list from SymPy decides nothing.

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
- a polynomial in a piece past the third degree whose coefficients are not
  fractions, or fractions and i times them, or past the second with another
  name in them or any other number that is not real, and a cubic whose
  coefficients are not fractions where a root that is real is written with roots
  of numbers that are not; but one of two terms is answered, and one in a power
  of the piece is solved for that power;
- a number that no working shows to be 0 or not, at the edge of a range or on
  a cut;
- the gamma function, erf, a Bessel function or a factorial of x, but where the
  equation asks no value of it, as `1/Γ(x) = 0`, which has no solution; x under
  a sum, an integral or a limit; and inequalities.

The grammar draws some of these all the same, as what is inside a
piece and its coefficients fall out, so the share refused is not to come to 0.

### A miss is a row or a rewrite

An equation of the class that is refused is mended by a row or a rewrite, for
its whole kind, and never for that equation. **A new module on the path of
solve needs a reason, written in its change, why no row and no rewrite would
do.** Those known are families of solutions without end, their members with no
value, and a decimal proved to be a root.

The method is to stay small, or it is the routes again under one name. Its six
modules are `bridge/inner.py`, `rows.py`, `rewrites.py`, `stands.py`,
`decide.py` and `limits.py`: `make test-solve` holds the count of their lines
to `solving/held.txt` and fails past it, and a change that raises the count
says why in its pull request.

Each change to how solve works adds a line to `solving/mended.txt`: the issue,
the class it is for, and whether a row, a rewrite or something other mended the
miss. A new condition in a rewrite, a new table outside the rows and a new
predicate of zero, of sign or of what is real are other.

### The steps that make the method

A change that makes the method mends no miss of it, and is a `step` in that
list. These are the steps, those of issue #457, and nothing else is one:

| issue | the step |
| --- | --- |
| #459 | "no solution" is said only where it is proved |
| #466 | equations of numbers alone |
| #470 | equations with other names |
| #473 | an answer says what its solutions ask of the other names |
| #467 | what an answer leaves out is a set of remarks |
| #486 | the method answers one root or one power beside other names, and the two routes of those go |
| #502 | a polynomial with fractions for coefficients, in the variable itself, has the roots that solve gives of it alone |
| none yet | the other routes the method replaces are removed |
| #463 | one test of whether a number is 0, and of which sign |
| none yet | `sin`, `cos` and `tan` of what holds the variable, with other names |

A step with no issue yet is given its number here before it is in the list, and
`make measure-solve` stops at a `step` whose issue is not here. A step that also
adds a condition or a table for one kind of equation says so in a line of its
own, as `other`.

### The routes it replaces

A method beside the routes is one more route. So the decision is accepted once
all of these are gone from `bridge/`, and not before:

| route | goes in the step that |
| --- | --- |
| `radicals.read`, x under one root beside other names | is gone since #486 |
| `powers.read`, a power of a·x + b beside other names | is gone since #486 |
| `reals._by_cases`, absolute values taken by their signs | has the row of the absolute value and its rewrite do this over the real numbers |
| `roots._as_a_power`, c·(x + b)ⁿ + d multiplied out, asked for in seven places of `roots.py` | is that one too, and makes it one rewrite, made once |

A route goes once its own tests pass with the method in its place, and both give
the same replies, or the same answers written another way, to equations drawn
from the class the route takes.

**`radicals.read` and `powers.read` went with #486.** An equation with other
names whose variable is in one square root, or in one whole power of a·x + b, is
asked of the method first (`inner.Method`, `is_in_one`), before any route.

- What the two routes had of their own was how a root is written, and that stays,
  in `powers.py`, and is the row of a whole power's: the n roots with the plain
  one first, `x² = a²` as a and −a. It is given them as well by the polynomial that
  is a power multiplied out, which is `roots._as_a_power`'s and goes with it.
- The first of roots too long to list is given still, or the first two of an even
  index, and the answer says that there are others: `powers.of_a_power` says when it
  leaves some out.
- Of what is under the one root, as in `E = √(p²c² + m²c⁴)` for c, the method takes
  the roots that `roots.of_factors` writes of such a polynomial alone.
- `radicals.py` keeps whether a root that another route gives is one at every
  value of the names, and goes with the last of those.
- A root that is seen to be one at none of the values tried is not given, by the
  method or by a route after it, as (a − 1)⁴ of `√x = −(a − 1)²`, which is one where
  a is 1 alone. The routes gave it, and said that a value that needs a square root to
  be negative is no solution.
- The method says "no solution" where it is shown at every value of the names, so not of
  `(a + 1)√x = −2a − 2`, as every number from 0 up solves it where a is −1. That was
  answered with "no solution" by `radicals.read`, and is refused.

**Since #502 a polynomial past the second degree with fractions for coefficients, in the variable itself,
has the roots that solve gives of it typed alone,** and one place writes them (`roots.py`).

- They are those `roots.written` has, where each is
  exact and stands its check. An answer has each as long as the polynomial alone has it, 50 operations, where
  a solution of the method's own has 20, and leaves it as it is written there. Otherwise they are isolated,
  as they are in a piece.
- With real numbers that are not all fractions for coefficients, a cubic has SymPy's formula, in the variable
  and in a piece: `e^(3x) + eˣ = π` has one solution. Its roots are those that solve gives of the cubic
  typed alone, and not always as it writes them there: `x³ + x = ln 2` is given in decimals, and
  `e^(2u) + e^u = 6` with x³ + x for u exactly. A root that is real and that the formula writes with
  roots of numbers that are not is not shown to be real, and the equation stays refused, as
  `x³ − 3x + ln 2 = 0` is typed alone.
- With other names in its coefficients it is declined as it was, but where the equation `is_in_one`. To
  ask `roots.of_factors` of every one in the variable answers `e^(x³ − ax² + bx − ab) = 1`, and changes what
  nine saved answers of other routes say beside the same solutions, and has two saved equations take over
  1 s that took under 0.1 s: that is left for the step that ends `is_in_one`.
- The formula for a quartic of such numbers is not asked, nor one with a coefficient that is not real, as
  `limits.py` says with the figures: SymPy does not end on some of them, and an equation refused at once,
  or shown to have no solution, would run past the limit of time.

**What `is_in_one` is.** The method asked first, for one class of equations, while
other routes remain. It differs from the method asked last in these:

1. the gate: which equations it takes, over the complex numbers alone;
2. a root of a power of a line is written by `powers.solved_for`, and what a root or power
   is to be is written as a number where it is one whatever its names are;
3. the roots of such a power are those of `powers.of_a_power`, some of which may be
   left out, and up to 200 of them;
4. a polynomial under the root has the roots that `roots.of_factors` writes (one with fractions for
   coefficients past the second degree has those it has alone in every equation since #502);
5. a root is factored where that is no longer, may be as long as `powers.py` has it, and
   stays in the order it was found in;
6. where what every root asks has no writing and is met wherever it was tried, as of
   `√x = 1 + ai`, a remark says so in place of a refusal.

It goes with the last route: by then each of the six is the method's for every
equation, or is gone.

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
- **narrow**: an answer whose statements of the other names leave out values at
  which its solutions are all there are and each is one;
- **others**: a reply that says there are others, which hides one left out,
  so how often it is said is counted;
- **refused**: any other sentence, and a request stopped at 10 s of the
  processor's time.

A solution said to be none where the equation divides by 0, or needs a square
root to be negative, is excused for that alone: where the judge finds that the
equation does not divide by 0 there, and that no root of an even index taken as
minus itself would make it one, the reply is false. What an answer says of the other
names in statements is held to both ways, at values on the edge of each statement
and to each side of it too: where all are met the solutions listed are to be all
there are and each is to be one, and the reply is false where that is not so.

Solve's own method is also asked by itself, for every solution of each equation,
and why it declines is counted, in its own words. A share refused can fall with
every route still in place, so what the method alone declines is the figure that
says how far it is from taking the place of the routes. What it raises that it
was not written for is listed apart, as a fault to mend.

A change to how solve works is held to: no false answer on a seed not used
before; *never* no more than before; no kind refused more often; no more than
15 % more time, side by side; each saved reply the same, or the same answer
written another way, or read by hand; and no true "no solution" lost.

## What it costs

- The method cannot be steered by one reported equation at a time, and a
  report can wait for the row its kind needs.
- A sentence such as "no solution" is said less often at first: where today
  it is said without a proof, and is right, it is to be proved or refused.
- With other names a solution found in two ways is listed twice where it is written two ways:
  `(eˣ − a)(e^(2x) − a²) = 0` lists ln a and ln(a²)/2.
- A pole of tan, cot, sec or csc of names alone is not asked of the names: `eˣ + tan a = 1 + tan a`
  is answered as though tan a had a value where a is π/2.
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

**The judge since.** Those false answers were counted by a judge that gave a
name few numbers below 0 or past π where there were two, and that excused a
solution for whatever reason it failed once the reply said "not where it
divides by 0". It now gives each name both signs by itself, near 1 and past π.
By it `f4938911` refuses 478 of the 894 equations of the seeds 32, 33 and 34,
53 % (193 of 541 of numbers alone, 285 of 353 with other names), and 8 answers
are false: 2 say "no solution" where there is one, and 6 are given at every
value of a name that goes through ln or an inverse function (#421). Of the
2,956 saved replies 6 go from right to false, which makes 162.

**The method alone.** It was first asked by itself once #459 had brought it in,
on the 596 equations of the seeds 33 and 34, not used before
(`make measure-solve SEED=<n> COUNT=300 BESIDE=<a checkout of f4938911>`):

| the method alone | asked | declines | refused by solve too |
| --- | --- | --- | --- |
| numbers alone | 361 | 70, 19 % | 47, 13 % |
| with other names | 235 | 144, 61 % | 139, 59 % |

- By seed, of numbers alone: 36 of 180 and 34 of 181 declined, 25 and 22
  refused by solve too.
- Solve refused 321 of the 596, and `f4938911` 319: the 2 between them are its
  two false "no solution". Of the 321 the method declines 186, and does not
  decline 135, as solve asks it only where it was about to say "no solution".
- The first reasons of the 186: a polynomial past the second degree whose roots
  are not isolated 46, a sign not decided 39, what is inside a row with no end
  not shown to be real 33, what a solution asks of another name not said 18, and
  a range not decided 15.
- With another name in it, a solution whose range is not decided is found and is
  no decline, though the method does not say where it holds. So the 61 % is the
  least it can be said to decline.
- It met nothing it was not written for.

The judge is right on 115 replies known to be right or wrong, at the edges of
the ranges and on the cuts among them (`solving/tests/test_judge.py`). It is
blind where a solution lies outside what its structure and its search reach,
and it does not judge a gamma function, erf, or a number too large to hold: 3
of the 2,956 saved replies, and one more takes it over a minute. The equations
are drawn, and are not what people type; nothing here was run on a phone.

## Kill criterion

The reading is `make measure-solve BESIDE=<a checkout of f4938911>`, on 300
equations or more of a seed not used before. The decision is wrong, and a
route for each kind is as good, if once the method answers equations of
numbers and those with other names

- the share refused is not below half of what that checkout refuses of the
  same equations; or
- the method alone still declines more than 10 % of the equations of numbers
  alone, about half of its first reading above, whatever the routes beside it answer;
  or
- a false answer comes of the method on two seeds one after the other, and no
  row or rewrite explains it; or
- `make measure-solve SET=saved` shows a true "no solution" lost that no row
  gives back.

It is also wrong, whatever the figures, if three misses one after another are
mended by something other than a row or a rewrite: then the rows are not where
the work is. A step that makes the method is no miss, and neither counts nor
comes between two that do. `solving/mended.txt` is that reading, and
`make measure-solve` says how many the last ones are.

**That count is reached with #473: the last three are `other`.** They are what
is shown of a value with names at every real value of them and the odd root of
what has a name in it, both of #470, and what brings a statement of the names to
its shortest, of #473. All three are about what is said of the other names, or
shown of a value that has them, and none is about finding x. What was read: the
rows and the rewrites still answer what is answered, and of 1,213 equations
asked with single rules of the statements taken away no answer went wrong, and
at most a few were refused or said by the names alone. So the method stays, and
`decide.py` does not grow by another rule for one kind. If a further kind needs
one, that is the time to put a general way of deciding inequalities in its place.
