# ADR 0013: A line is built once as the app reads its powers

- **Status:** Accepted, by the change that closes issue #497.
- **Date:** 2026-12-29
- **Depends on:** [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md),
  [ADR 0008](0008-an-expression-is-held-as-it-was-typed.md),
  [ADR 0012](0012-solve-is-one-method-with-rows.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The app reads a power to a fraction p/q in lowest terms, q odd and above 1,
of a real number below 0 as the real power: ∛(−64) is −4, and x^(p/q) is
(−1)^p·|x|^(p/q). Every other power is the principal one. SymPy reads every
power as the principal one, and joins the powers of one thing as an
expression is built, by rules that hold of principal roots alone: to it
∛a·⁶√a is √a.

So what SymPy built was not the line. Expand and factor gave √a for ∛a·⁶√a,
its derivative was 1/(2√a), and a line of numbers alone, (⁶√(−1))², was
given as ∛(−1), which the app reads as −1 where the line is ½ + (√3/2)i.

Simplify alone had been mended (issue #479), after the fact: it built the
line a second time as it was typed, with SymPy's evaluation switched off,
read that, and compared it with SymPy's answer. That was eleven functions
of `bridge/operations.py` for one operation, and switching evaluation off
empties SymPy's cache, so the next request started without it. Each other
operation would have needed the same again.

Solve's own method already had a reading of its own
([ADR 0012](0012-solve-is-one-method-with-rows.md)): an odd root of what
has a name in it is a function, `rows.OddRoot`, which SymPy joins with
nothing.

## Decision

**A power is read in one place, `build.power`, as a line is built, and every
operation works on the line so read, but those named below.**

- A power to a fraction whose denominator is odd, of a number below 0, is
  the real power. Of what has a name in it, it is a whole power of
  `rows.OddRoot`, made by `rows.odd_root`: SymPy's own power where what is
  under it is shown never to be below 0, as the two are then one, and
  otherwise the function, which has its own slope, its own value and its
  power in lowest terms. So it is of a number whose sign SymPy does not
  tell, and of what holds an integral, a sum, a product, a limit or a
  derivative not yet worked out, of which nothing is asked until it is.
- What an operation gives is written for the app to read it as what it is
  (`write.write` with `read`): an odd root as a root, and a power of SymPy's
  own to such a fraction, of what may be below 0, as the whole power of a
  root of twice the index, as a^(2/3) is (⁶√a)⁴.
- That writing is right of a power that is the principal one: one the
  building made, or one SymPy joined of such. **Where SymPy makes a power
  after the line is built that is not that, the operation reads it again
  with `build.power` before it is written.** There are five such places:
  1. Substitute: a power whose exponent has the variable in it is held
     unmade while the value is put in, and read then.
  2. A limit, a sum, a product and an integral from one number to another
     are worked out with SymPy's own powers, and what each comes to is read
     as the app reads it written; an odd root of one is made again of what
     it came to.
  3. Integrate: SymPy is asked with each odd root as its own power, and
     what it finds is read as written and given once its derivative is the
     line.
  4. Series: on each side of 0, a root of what is u₀ at 0 is that of u₀
     times SymPy's own power of 1 + (u − u₀)/u₀, or a power with the sign
     of what is under it there; a power to a fraction of names, with no
     variable in it, is a name of its own while the series is taken, but
     an odd root of what is never below 0; and a power of a name that
     SymPy makes on the way is read as written. An odd root of what is
     real at 0 and is not shown to be real just past it has no series, but
     where the line's first term is past the order and the series is 0.
  5. Simplify: what it gives of any line is held to the line at points,
     each worked out by itself in decimals, and is the line where the two
     differ there. SymPy's simplify has rules that hold of no root, and
     makes cosh π + i·sinh π another number.

These work with SymPy's own powers throughout, and their answers are read
as the app reads them:

- solve's routes and the eigenvalues of a matrix (`operations.OWN`). Solve's
  method reads its equation as typed, by `build.power` too
  (`inner.constant`);
- what is inside a limit, a sum, a product and an integral from one number
  to another (`build.OWN`);
- the graph's requests: `sample.py`, `points.py`, `meets.py`, `solved.py`
  and `solutions.py`;
- a matrix to a fraction.

The second building of #479 is gone, and no operation switches SymPy's
evaluation off but solve, which checks its roots against the equation as
typed (`build.as_typed`).

## What it costs

- A line of odd roots costs more to build: what may be below 0 is asked of
  each by a proof. The figures are under Evidence.
- An answer can be longer than it need be: a power is joined with an odd
  root only by a rule that holds whatever the names are.
- Solve's six modules have 3,396 lines where they had 3,368: `rows.OddRoot`
  gained its slope, its value of a number, its power in lowest terms and
  whether it is finite, which every operation works by.
- An odd root prints as its own power while a line is factored
  (`operations.Printed`): SymPy orders a polynomial's generators by what
  each prints as, and draws the points it factors at in that order.
- Each of the five places above is one more that must hold. A sixth that
  is not found gives a wrong answer and no refusal.

## Evidence and its scope

The engine before this decision (`d793f26f`) and after it, on a Mac that was
doing other work. mpmath at 80 digits, in the app's reading written out with
none of the engine's code, judged each reply at values of the names on both
sides of 0: against the line, a difference quotient of it for a derivative and
an antiderivative, the line with the value put in, and how fast a series
nears the line as its variable nears 0. The requests were drawn from seeds and
asked on Python 3.14 with the bridge's check of its string hash taken out.
24,997 of them were asked of the pinned interpreter too: 6 replies differ, each
by which of two factors has the sign, or the order of two terms.

63,624 requests in 12 sets, all but 290 integrals on lines drawn with roots:

| operation | requests | unequal before | unequal now | right before | right before and not now |
| --- | ---: | ---: | ---: | ---: | ---: |
| expand | 9,932 | 864 | 10 | 8,803 | 0 |
| factor | 8,300 | 821 | 1 | 7,469 | 0 |
| the other forms | 6,900 | 745 | 1 | 6,145 | 0 |
| simplify | 10,432 | 74 | 10 | 10,091 | 0 |
| differentiate | 7,565 | 594 | 2 | 5,402 | 3 |
| substitute | 5,950 | 690 | 2 | 5,161 | 1 |
| series | 6,842 | 543 | 27 | 1,865 | 0 |
| integrate | 1,075 | 52 | 23 | 620 | 0 |
| partial fractions | 500 | 73 | 0 | 349 | 0 |
| determinant | 900 | 95 | 0 | 805 | 0 |
| inverse | 900 | 128 | 0 | 658 | 4 |
| transpose | 900 | 37 | 0 | 863 | 0 |
| eigenvalues | 900 | 56 | 56 | 435 | 0 |

- 2,528 of them are not in the table: a limit, a sum, a product and a decimal,
  where 1 limit is unequal, as it was, and every right reply is right, and row
  reduction, which was not judged: 898 of 900 replies are the same, and one is
  refused, of a matrix with no inverse, which was given as the identity.
- Of the 133 unequal now none was right before. 118 are the replies there
  were, 14 were unequal before and are written another way, and one was
  refused and is right, 1/a¹² to order 5, past the judge's rounding.
- The 8 right before and not now: a derivative and a substitution that need
  the derivative or the conjugate SymPy has of an absolute value, which
  cannot be written, and the inverse of a matrix that has none, are refused;
  two derivatives and three inverses divide by 0 at a point where what they
  are of has a value.
- 262 series that were refused are given, and 15 that were unequal are
  refused.
- 6,696 requests of seeds used for nothing while this was made: 544 unequal
  before and 15 now, each the reply it was, and all 5,234 right before are
  right.
- 11,152 requests of seeds drawn after it was made, 1,788 of them on ordinary
  lines: 683 unequal before and 8 now. Of 9,377 right before, 2 are not: an
  inverse divides by 0 at a = 1 and −1, and `(√a)^(n + 1/3)·√a` with 1/5 for
  n is given as `a^(4/15)·√a`, unequal where a is below 0, as SymPy joins the
  power of √a to one of a as the line is built.
- 11,932 requests on lines with no power to a fraction but a square root:
  11,907 replies are the same byte for byte. The other 25 are substitutions
  into a root under a square root, unequal before and right now.
- Time a line, in thousandths of a second, the least of four passes, by the
  lower of two rounds. 1,660 lines of roots: expand 0.97 and 1.54, factor 1.33
  and 2.06, the forms 1.20 and 1.91, substitute 1.64 and 2.47, differentiate
  3.38 and 2.61, simplify 11.8 and 6.7. The ordinary lines: expand 0.55 and
  0.58, factor 0.79 and 0.82, differentiate 1.85 and 1.91, simplify 9.5 and
  9.5, substitute 0.91 and 0.99.
- Of all 75,556, 156 that took over 1 s take less and 17 that took less take
  more; 70 stopped at 20 s no longer are and 3 are that were not, each of
  which was refused.

It was not run on a phone.

## Kill criterion

This decision is wrong if an operation needs a reading of its own that
`build.power` cannot give it. The readings:

- `make test-bridge`: `ReadingTests` in `bridge/tests/test_operations.py`
  draws lines from seeds and holds what expand, factor, the other forms,
  differentiate, substitute, integrate and series give to the line's value
  by Python's own complex numbers, on both sides of 0. If a class of lines
  fails there and cannot be mended at `build.power` or at one of the five
  places, the decision is reopened.
- `make measure-solve SET=saved`: 2,956 saved replies. If one changes in
  substance by a change to the reading, solve's method needs a reading
  apart from the other operations', and the one place is two.
