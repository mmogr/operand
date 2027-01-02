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
`√(x^(2/3))` as the cube root of x, and so lists 8 for `√(x^(2/3)) = 2` and not
−8, which is one too.

### The class

R is a polynomial or a quotient of two, with numbers for its coefficients, or
other names. An equation of the class is one of these.

| | |
| --- | --- |
| R(x) = 0 | a polynomial or a quotient |
| R(g) = 0 | in one piece g = f(u), where u is a polynomial in x, or a piece itself, to a depth of three |
| S₁ · S₂ = 0 | a product of such equations, or what factors into one |
| what a rewrite makes one of these | sums of logarithms; powers of one base, or of two; two or three roots, or a root with x beside it; powers of one root; absolute values, beside other pieces or inside them; sinh, cosh and tanh with a power of e; sin, cos and tan of one u |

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
- a polynomial in a piece past the second degree with another name in its
  coefficients, but for one of two terms and one in a power of the piece, which
  is solved for that power; and one whose coefficients are not fractions with a
  root that is one twice, where no factor shows it;
- a number that no working shows to be 0 or not, at the edge of a range or on
  a cut;
- the gamma function, erf off the real line, a Bessel function or a factorial of x, but where the
  equation asks no value of it, as `1/Γ(x) = 0`, which has no solution; x under
  a sum, an integral or a limit; and inequalities.

The grammar draws some of these all the same, as what is inside a
piece and its coefficients fall out, so the share refused is not to come to 0.

### A miss is a row or a rewrite

An equation of the class that is refused is mended by a row or a rewrite, for
its whole kind, and never for that equation. **A new module on the path of
solve needs a reason, written in its change, why no row and no rewrite would
do.** Those known are families of solutions without end, their members with no
value, and a decimal proved to be a root. Linear equations in several unknowns are
another: a row and a rewrite each undo one equation for one name, and say nothing of
two together. They have three modules, `bridge/systems.py`, which reads the equations and
says what they come to at a place, `bridge/asked.py`, which says what a number in them
asks of those to have a value, and `bridge/linear.py`,
which eliminates; an equation for one unknown alone asks none of them, but one of matrices does.
An unknown matrix is its entries, each an unknown: `bridge/systems.py` multiplies the sides out in
the order typed, each entry is one equation, and there is no list of forms. Polynomial equations
in several unknowns are another, for the same reason: a list made by solving for one unknown
and putting it into the rest says nothing of what it lacks. They have three modules, which
`systems.py` hands what is not linear to, but for matrices. `bridge/ideals.py` counts the solutions and gives
them as the roots of one polynomial, by whole numbers and with a proof in each answer, and
`bridge/polynomials.py` reads the equations and writes the solutions. The solutions are
counted and found without SymPy's Gröbner basis, its resultant or its solvers. An exact root
of the polynomial of one unknown is written by its solver, as it is for one unknown, and then
is proved to be that root, or its decimal is given. Where there is no end of solutions
`bridge/endless.py` gives them as families, by three rules and none for a shape: a product is
0 where a factor is, nothing is divided by that is not shown or taken not to be 0, and what
nothing fixes is any number. A curve that does not factor needs the root of an expression with
a free number in it, which would be a fourth, and is refused. What an integral, a
sum, a product, a limit or a derivative comes to is worked out as it is for one unknown
(`bridge/templates.py`), and as there it is said that others are not given where it has a
letter in it that it does not run over: no case turns on such a letter. A power to a
decimal, as e^(−0.693), is one symbol while a polynomial is taken apart, by
`bridge/shared.py` with `bridge/factors.py`, which solve nothing: SymPy takes it as the
693rd power of a root of e. What is asked of the names is factored by them too, in
`decide.py` and `stands.py`.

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
list. These are the steps, those of issue #457 and #606, and nothing else is one:

| issue | the step |
| --- | --- |
| #459 | "no solution" is said only where it is proved |
| #466 | equations of numbers alone |
| #470 | equations with other names |
| #473 | an answer says what its solutions ask of the other names |
| #467 | what an answer leaves out is a set of remarks |
| #486 | the method answers one root or one power beside other names, and the two routes of those go |
| #502 | a polynomial with fractions for coefficients, in the variable itself, has the roots that solve gives of it alone |
| #474 | a polynomial of numbers, in the variable or in a piece, has all its roots, and a list of SymPy's is given only where it is shown to be whole |
| #500 | over the real numbers the method undoes an absolute value, and the route that took one by its signs goes |
| #606 | where a function is real, its ends, its poles and its corners are in its record, and one function reads it |
| #600 | an answer to an equation with other names is given in every case of them |
| #638 | the cases of one equation and those of several are found, joined and written by one way |
| none yet | the last route the method replaces is removed |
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
| `reals._by_cases`, absolute values taken by their signs | is gone since #500 |
| `roots._as_a_power`, c·(x + b)ⁿ + d multiplied out, asked for in seven places of `roots.py` | makes it one rewrite, made once |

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
- The method notes what it took not to be 0 (`inner.Taken`), and which of those leaves a part of the equation 0 for
  every number, as a + 1 does in `(a + 1)√x = −2a − 2`. "No solution" is said where that is not 0, since #600, and
  what is so where it is 0 is a case of its own. It is said at every value of the names where that is 0 at none, as
  b² + 1.

**Since #600 an answer is given in every case of the other names.** `stands.py` gives every statement that the
solutions are under and drops none (`stands.Needs`): what the method took not to be 0, what the equation as typed
divides by, tan a among them where cos a is 0, what a solution divides by as it is written, and each bound.
`bridge/whole.py` asks for the cases of them.

- Where a part is 0, what makes it so is put into the equation as it was typed: −√2 and √2 for a of a² − 2, and of
  a·b − c² what a is by the others, c²/b, and 0 for both b and c. Solve is asked of that, by the way any request goes.
  So `0·x = b` says what it says when it is typed, and the cases of that are cases of the first. It goes 3 names deep, to
  8 cases, and asks solve at most 16 times. That count is what bounds the work, as the bridge has no clock:
  `a/(x − b) + c/(x − d) + g/(x − h) = 0` is asked 13 times more and takes 8 times as long. Where the app stops it, the
  first case is given.
- Where a bound fails that every solution is under, there is none, as of `eˣ = a` where a ≤ 0. That needs no asking,
  and is said only where the value of the bound is always a number.
- No two cases hold together. Those with one answer where a name is 0 or another number are one case, a case shown to be
  met by no real numbers is none, and a statement that what is 0 in the same case decides is not said, as k ≠ 0
  where k = 1.
- A line is said to have no value only where that is so at every value of the names. `1 − 0⁻ⁿ` has one where n is
  below 0, though SymPy takes it for none, so of a line with 0 to a power with a name in it that is not said, and the
  case that makes one is not given: `M = Pr/(1 − (1 + r)⁻ⁿ)` says r ≠ −1, and at r = −1 that others are not given.
- That a power with a name in its exponent has a value is not told of, nor that Γ or a factorial of a name has.
  `T = a·rⁿ⁻¹` gives T with nothing said, and that has no value where r is 0 and n is below 1.
- What is not worked out is said to be left out (`"others":"not-given"`): a part that no name is found to make 0, as a² + b², a
  bound whose other side is not told, as `A/P > 0`, a case past those counts, and one that fails or is stopped. None of
  that is a fault of the first case, which is given as it is.
- Where a route answers and the method does not have the same solutions, a polynomial's are under what its highest power
  is times and what they divide by. So are those of a quotient of two, by what is over the line, as
  `S = a(1 − r³)/(1 − r)` has two where a ≠ 0, and its remark still says that one is none where it divides by 0. Of any
  other nothing shows where they hold, and the answer says the names alone.

*Why it is a module of its own.* A row or a rewrite says how one equation is solved. This solves none: it says of which
equations solve is asked again, and what is made of the answers, and it has no rule for any kind of equation. It is not
in `stands.py`, which is asked for the solutions of one equation and does not know what solve is.

**Since #638 one equation is a system of one.** `whole.py` and `systems.py` each had rules for which name makes a part 0,
which cases are one, what a case decides and how "not 0" is written, and gave one equation other cases than the same with
`y = 1` beside it. Those four are now in `bridge/places.py` and nowhere else. Each of the two says only what its equations
come to at a place, `whole.py` by asking solve and `systems.py` by elimination, and whether two answers are one.
Where there is no solution, what the equation asks to have a value is said too: `√8/a + x = x + a` has none at a = 0.
What is no real number under the bounds of a case is not said there not to be 0: of `(eˣ − p)/(x + q) = 0` where p ≤ 0
there is no solution, and that q is not −ln p, which has no value at p = 0, is not said. Where a statement has no value in
its own case and that is not a case beside it, the answer says that others are not given.

**Since #502 and #474 a polynomial past the second degree has all its roots, in the variable itself and in a
piece,** and one place writes them (`roots.written_in_full`).

- With fractions for coefficients they are the roots that solve gives of it typed alone, where each is
  exact and stands its check, and otherwise they are isolated. A solution may be as long as a root of a
  polynomial typed alone, 50 operations, whatever it comes of: one length for all.
- With other real numbers for coefficients a cubic has SymPy's formula: `e^(3x) + eˣ = π` has one solution. Its
  roots are those that solve gives of the cubic typed alone, and not always as it writes them there: `x³ + x = ln 2`
  is given in decimals, and `e^(2u) + e^u = 6` with x³ + x for u exactly.
- Where the formula writes a root that is real with roots of numbers that are not, and past the third degree,
  they are isolated, by the discs that isolate those of fractions (`isolate.py`). A coefficient is then a
  fraction and how far off it the number may be, which is counted into the radius of each disc, so what
  is shown holds of the numbers themselves. Two roots that are one are not told apart so, and the equation is refused.
- One whose coefficients are not all real is times its conjugate one whose are, the square of its real part and
  that of its imaginary one together, and its roots are those of that one at which it is not shown not to be 0.
- So such a polynomial is first taken as its factors, with a letter in the place of each number that is no fraction
  (`parameters.factors_of_numbers`): x² − (2 + e)x + 2e is (x − 2)(x − e), and (t − π)²(t + 1) multiplied out has
  π once. With i among its numbers it is factored over the fractions and i, so t² − (πi + 1 + i)t + πi(1 + i) is
  (t − πi)(t − 1 − i). √6 is √2·√3 there. A factor that shows only by what
  the numbers are, as that √2·√6 is 2√3, is not found.
- With other names in it it is declined, but where the equation `is_in_one`, or
  the polynomial is one of numbers times what has the names. To ask `roots.of_factors` of every one in the variable
  answers `e^(x³ − ax² + bx − ab) = 1`, and changes what nine saved answers of other routes say beside the same
  solutions, and has two saved equations take over 1 s that took under 0.1 s: that is left for the step that ends
  `is_in_one`.
- The formula for a quartic of such numbers is not asked, as `limits.py` says with the figures: SymPy does not end
  on some of them.
- SymPy itself gives the roots of a polynomial in a piece by formula alone, and where those are fewer than its degree
  gives them as though they were all: two of the seven of `(ln x)⁷ − (ln x)² = 1`. With its formula for a quartic,
  and for a cubic whose coefficients are not all fractions, it runs past the limit of time of some, as
  `(ln x)⁵ − 2(ln x)² + 1 = 0` and `x³ + 25x² = ∛3`, which the method answers in under a second. It is asked of none
  that has a factor past its formulas (`reals.is_past_formulas`), whatever stands beside that, and the method answers.
  Nor is it asked of a product of numbers alone whose factors are not all in one part of the equation, as
  `(x − π)((sinh⁻¹ x)⁵ − 5) = 0`, which took it a minute: the method has the solutions of each factor in 0.2 s.
  A root of a line, as √x or ∛(2x − 1), is such a piece. SymPy has x and √x for two letters, and ran past the limit of
  time on 45 of 200 such polynomials drawn, so the question is asked of the polynomial in the root.
  A function of an angle has families of solutions, and is left to SymPy's real solver.
  That is asked with sec, csc and cot as what each is 1 over (`rows.by_one_over`), and what it undoes them by is
  written so too: it gave `sec x = 8` as sec⁻¹ 8, which the app has no key for, and the line was refused.
- A list SymPy gives of an equation of numbers is taken only where it is shown to be whole (`operations._in_place_of`):
  where the method shows as many solutions, each once, or where there is one and the equation has one at most, as with
  the variable once inside a logarithm (`stands.is_one_to_one`). Otherwise the answer is the method's, as
  `(x − 1)((ln x)⁵ + ln x − 3) = 0` has six solutions where SymPy lists 1. Where the method shows nothing the
  real solutions are looked for, and where those are not shown to be all of them the equation is refused. That refused
  two right answers with absolute values until #500, `sinh|x| + cosh x = 4` and a sum of seven.
  A polynomial has as many roots as its degree, and is not asked of the method. The solutions with no end of an
  equation in sin, cos or tan are no list, and are held to a scan of one turn of it, or of a stretch of the line where
  it does not repeat (`families.py`).
- With other names in the equation a list the method does not have stands, unless at numbers drawn for the names the
  equation has more solutions than it: `((ln x)² + a)⁵ = 1` is refused, of which SymPy lists two of ten.
- A solution at which the equation has no value as it was typed is none, by whatever route it comes: tanh(tanh⁻¹ x) = 1
  is x = 1 to SymPy, and tanh⁻¹ 1 has no value.
- How small a number is says nothing of whether it is 0. What is within 10⁻²⁵ of 0 is asked of by
  its own digits (`decimals.is_told_from_0`, `decimals.sign`), and else exactly, and at a candidate where too few digits are left the
  parts are worked out to four times as many. So `x³ + √2·x = 10⁻³⁰` has its root near 0.
- erf has a row on the real line, where it goes up from −1 to 1 and is each number between once (`rows.Rising`). What
  undoes it has no key, so a solution is a decimal: `erf x = ½` has 0.4769….
- On the real line sinh, cosh and tanh of what is real are undone to their inverses where they are a number
  (`rows.undone_on_the_line`), and not to the logarithm that their powers of e make: that writes the number twice,
  and an exact solution of a cubic in one was past 50 operations.

**Where a function is real is in its record (#606).** A record holds the stretch of the real line
between whose two ends its function is real, whether it has a value at those (sin⁻¹ has at ±1, ln has none at 0),
what it divides by, and the numbers at which it has a corner (|x| and ∛x at 0). A power has the record that its
exponent gives it (`rows.of_power`).

- `rows.needed` says what a function or a power asks of what is inside it to be real, and where it has no value.
  `decide.real_where` and `decide.is_real_valued` are made of it, and `reals.py`, `members.py`, `gaps.py`, `tidy.py`,
  `poles.py`, `areas.py`, `bounds.py`, `check.py` and `stands.py` read the record where each had a list of functions or a
  rule of its own.
- One question the record does not answer: whether 0 to a power with a name in it, as xᵃ, has a value. The record says of
  such a power only that it is real above 0. `gaps.py` asks what the exponent is where its base is 0, as xˣ is 1 at 0, and
  `stands.py` takes the power to be below 0 where it is written so.
- A function that is 0 at an end of where it is real, as cos⁻¹ x and cosh⁻¹ x are at 1, is so to half the order of what
  it is of: cos⁻¹ x is as √(2(1 − x)) there, so ∫₀¹ 1/cos⁻¹ x dx has a value and that of its square has none. `poles.py`
  takes the ends in the record for places at which a line is not smooth.
- Whether an expression in names is ever below 0 is asked by `decide.always` alone, which has the rules that `pieces.sign`
  and `real_form.py` had beside those of `decide.asks`. What SymPy says of one part by itself is asked of SymPy. It takes
  a^(2/3) for its principal power, which is never below 0 where it is real, and is not real for an a below 0.
- With more parts shown to be real, SymPy's real solver is asked of more. Of a function of a cubic or more, as
  ln(2 + tanh(x³ − x − 1)) = ½ has, the method is asked first (`reals.is_past_formulas_inside`): that solver did not end
  in 60 s, and the method gives the root in 0.3 s.
- What has no record is refused, or is not shown to be real: Γ, a Bessel function, a factorial, and a function that is
  not defined.
- What a function is undone by, which way it goes and how it is worked out are other questions, and keep
  their own tables: `surds.UNDOES`, `decide.RISING`, `poles.RISING` and `check.ONE_VALUED`.

**`reals._by_cases` went with #500.** An equation with an absolute value of what holds the variable
left in it, once the variable is real, is not asked of SymPy's real solver. `reals.py` refuses it, and the
method is asked as it is of any equation the routes refuse: over the complex numbers first, where an
absolute value is never below 0 or off the real line, and over the real numbers where its row has no end.

- Where no absolute value can be what it is to be, the reply is of every number: `x/|x| = 0` says
  "no solution" where it said "no real solution", and `(x − 1)(|x| + 1) = 0` gives 1 and does not say that
  the real solutions alone are listed.
- What SymPy finds false as it builds it with the variable real is still said to have no real solution, on
  that, the scan and the method finding none, as of `|x| = −cosh x`.
- Up to five absolute values are taken by cases (`limits.MOST_CASES`), as the route took five, and those of a
  number times one thing have one sign between them. They are taken wherever they stand in the pieces, as
  the route took them: `e^|x| + eˣ = 6` is e^x + eˣ = 6 and e^(−x) + eˣ = 6. Where they stand inside other pieces
  alone that is asked last, as most of those come apart by another rewrite.
- e to whole numbers of logarithms is a product, so `e^(2·ln |x|) + |x| = 6` is a quadratic in |x|, and on the
  real line ln eᵘ is u where u is real.
- `|x| = 6.626/10³⁴` has its two solutions, which the route gave, by what tells a small number from 0 since #474, and
  `|erf x| = ½` has ±0.4769… by the row of erf.
- On the real line a root of a polynomial in the variable itself that is not real is no candidate. A sum of
  absolute values whose cases each come to a cubic has a third of the candidates, and neither the 200 allowed
  nor the work allowed is passed for them.
- What it asks of other names differs from what the route asked in two classes. Absolute values of a number times
  one thing have one sign between them: `|2x| = b|x|` gives 0 where b is not 2, and no longer asks that b is not −2,
  where 0 is the one solution too. And e to a number of logarithms is a product, which is asked not to be where a
  logarithm has no value: `e^(2 ln x) = b` asks that b is not 0.
- A single value of a name at which two solutions are one number can be left out, as before: `||x| − b| = 2` holds
  where b ≥ 2, and with the same four solutions where b is 0. A statement that is so there too is b²(b − 2) ≥ 0, which
  is harder to read than what it mends. The answer says that other cases are not given.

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
by a search that knows no structure, and holds each reply to them. An answer in cases is held case by case
(`solving/cases.py`): at numbers that meet what a case says, at those that make each statement of it just hold or just
fail, and where the names are 0 or alike. What it says is to be so there, no two cases are to hold at one of them, and
none is to hold at one only where the answer says that some are left out:

- **false**: a solution listed that is none, one left out with nothing said, a
  "no solution" where there is one, or a reply whose every solution holds at
  no numbers tried for the other names; and of an answer in cases, two that hold together, or none that does with
  nothing said;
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

**It is reached again with #474, whose last three are `other`:** the factors of a
polynomial with i in it, a number that is on a cut once that is shown, and a
logarithm of what is never below 0 as a real number. They came of SymPy's lists
being held to what the method shows, on equations SymPy answered and the method
did not: `√(x² + 1)⁴ + 2√(x² + 1)² = 1000` is one. None is a condition for a kind
of equation; each widens a test that all rows ask, of what is a factor and of what
is real. No row was wrong, and the method stays.
