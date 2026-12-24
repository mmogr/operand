# ADR 0010: SymPy asks its facts in one order, so a request has one reply

- **Status:** Accepted, by the change that lands it, issue #331.
- **Date:** 2026-12-24
- **Depends on:** [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

To settle a fact of a number, such as whether it is above 0, SymPy asks
the facts that would settle it, and shuffles them first
(`sympy/core/assumptions.py`). The shuffle draws from a generator SymPy
seeds from the system as it is loaded, so the order is new in every
process. What SymPy finds first decides which of its rules it then takes,
and they do not all come to the same thing.

So the same request had more than one reply. `√(x²)` with
`atanh(1.0000000001)` for x came back as it was in 2 processes of 8, as
the number in 3 and as minus the number in 3. Of 2,000 requests on numbers
near the limits of the functions, asked twice of one commit, 53 replies
differed. How long a request takes turned on it too: whether a whole
number of 10,000 digits is below 0 took 68 s in the processes that asked
first whether it is prime (issue #316).

A reply that is not one reply cannot be held by a test, a wrong one cannot
be found again, and a count of wrong replies taken twice does not come to
the same number.

## Decision

**The facts are asked in one order, by name, with the four that cost most
to settle after the rest: `composite`, `extended_negative`,
`extended_positive` and `prime`. `bridge/orders.py` puts that in the place
of SymPy's shuffle as the bridge loads. No generator is drawn from.**

Whether a whole number is prime or composite is a test for primes of it.
Whether a number is below 0 or above it, where no rule says, SymPy tells
from 2 digits of the number, which it works out each time it asks. By
name alone that was the third fact asked: simplify of `log(2^3000000)`
asked it 67 times, 0.2 s each for a logarithm of a whole number of
3,000,000 bits, and took 14 s in every process, where main takes 0.11 s
in 4 processes of 6 and 14 s in 2. With the two asked last it takes
0.1 s. More last is not better: with every fact of a sign asked last, 13
of them, the 14 s are back and a fact of a whole number costs a test for
primes again.

With it, three more things that differ between processes are fixed:

- SymPy draws the points it tries, as where it asks whether an expression
  is constant, from a second generator: it is seeded as each request
  starts.
- A name SymPy makes for its own working is numbered from a number drawn
  as SymPy is loaded, and sets are ordered by it: the numbering starts at
  one number.
- Sets of names are ordered by the seed strings are hashed with: the
  interpreter the app starts and the one the scripts start both have the
  hash seed 0, and the bridge does not load in one that has not, so the
  tests of either fail at once if its two lines of configuration go.

Each order it gives is one SymPy's shuffle could have drawn, so nothing is
asked of SymPy that it was not built to be asked.

Two other ways were measured and not taken.

- Seeding the shuffle as each request starts gives one reply to a request
  asked in the same place: two runs of the 2,000, 0 differ. But what the
  shuffle gives next turns on how many questions came before, and that
  turns on what SymPy has kept from earlier requests: asked in the reverse
  order, 15 of the 2,000 replies differ, and with SymPy's cache emptied as
  each request starts, 2 still do. It would also move whenever the bridge
  asks one question more.
- Emptying SymPy's cache as each request starts was to make a reply free
  of the requests before it. With the one order, and a sign held to its
  decimals (ADR 0009), it changes no reply of the 2,000, in either order
  of asking, nor of the 61 `make test-bridge` asks, nor of 528 ordinary
  requests asked three times over. It costs: a line's other forms take
  4.0 ms where they took 2.3, simplify 6 ms where it took 3.3, the points
  marked on a curve 18 ms where they took 16.5. So the cache is kept.
  Without ADR 0009's change it is not enough: of the 61, asked forward and
  then backward, 5 replies differed, each of a number SymPy took for 0
  from 2 digits, as `√(x²)` with acos(0.9999999999) for x was 0 asked
  first and the number asked after its integral; emptying the cache made
  the 5 one.

## What it costs

The one order does not make an answer right. It makes each wrong answer
wrong every time, where some processes had it right. Of the 557 requests
below that an oracle judges, it has 6 wrong, as the best of four seeds of
SymPy's shuffle has, where the others have 8, 9 and 9.

A seed is a choice among draws, and no seed is shown safe for every
shape. The second generator is where SymPy's factoring draws the points
it tries (`dmp_zz_wang`), and by the draw a factoring takes hundredths of
a second or does not end. Seeding it as each request starts changed no
reply of the 2,000; what it changes is time, which it makes the same each
time, short or long. Over 368 requests that lean on factoring and on the
points SymPy tries (polynomials in one to three names to factor and to
solve, some with √2, √3 and i, and solves with the variable in an
exponent or a function), asked under seeds 0 to 7 with the order kept,
the same 12 are not done in 6 s at every seed, and no other's time moves
by half a second. So the seed is 0, the first tried, and it is not shown
that another shape would not turn on it.

The first table made for this decision laid that cost on the order of the
facts. It was the seed: solve of `y² = sin(15a − 4)` for y was not done
in 60 s at seed 0 and took 0.02 s at seed 5, because the bridge factored
the equation, with `e^(15ia)` in it, to see whether y stood in an
exponent (`reals.may_be_short`). It does not factor now where the
variable is in no function and in no power but one to a whole number or a
fraction, where factoring always answered no: of 1,096 such equations and
ones with a power to a name, the answer is what factoring gave for each.
That solve takes 0.01 s at every seed tried; 66 like it, of which 47 were
not done in 6 s, all are.

Leaving the numbering of SymPy's own names as drawn changed no reply of
the 2,000 once the order was fixed. It is fixed all the same, as it is a
difference between processes.

The bridge reaches a name of a SymPy module that SymPy does not offer,
`shuffle` in `sympy.core.assumptions`, through the globals of a function
of that module, as the package puts a function over the module's own name.
`scripts/check_bridge.sh` refuses a function's globals anywhere in the
bridge but in that one line, once. A later SymPy may rename the name or
stop calling it: `OrdersTests.test_sympy_asks_its_facts_in_the_one_order`
fails then.

## Evidence and its scope

In the embedded interpreter, on a Mac, with the change that holds a sign to
its decimals (ADR 0009) in the tree, in processes of 50 s each. A row is
counted only once the order it names is shown to be the one SymPy calls:
the first table made for this decision had three rows for orders that
SymPy never reached, as they were set on the function and not in its
module, and each was a run of SymPy's own shuffle.

- Of 2,000 requests on numbers near the limits of the functions, asked in
  two runs of fresh processes, 0 replies differ; asked in the reverse
  order, 0; with SymPy's cache emptied as each request starts, 0; emptied
  and reversed, 0. With the shuffle seeded as each request starts in
  place of the one order: 0, 15, 18 and 2.
- An oracle that works each answer out apart from the bridge judges 557
  of them. Right, wrong, refused, not judged and not done in 10 s:

  | Order of the facts | right | wrong | refused | not judged | late |
  | --- | --- | --- | --- | --- | --- |
  | by name, the four last | 513 | 6 | 4 | 34 | 3 |
  | by name, `prime` and `composite` last | 508 | 7 | 7 | 35 | 4 |
  | by name alone | 506 | 7 | 7 | 37 | 4 |
  | by name, reversed | 506 | 9 | 5 | 37 | 4 |
  | SymPy's shuffle, seed 1 | 510 | 6 | 4 | 37 | 4 |
  | seed 2 | 510 | 8 | 3 | 36 | 5 |
  | seed 3 | 507 | 9 | 7 | 34 | 4 |
  | seed 4 | 506 | 9 | 7 | 35 | 4 |

  The second and third rows are the same replies to all 2,000; the first
  two were taken after the last change to ADR 0009's, and the rest before
  it. Asked in the reverse order, each of the first two rows is the same.
  The processor's time over the 2,000 is 147 s for the first row and 163 s
  for the second; the others took 184 s to 199 s when they were taken.
- Of 1,000 numbers made at random, every row has 803 right, 1 wrong, 11
  rightly refused, 10 not judged and 22 not done in 10 s, and no reply
  differs between rows. Of 1,100 requests with integrals, sums, products
  and limits inside expressions, 7 are not done in 10 s, in 153 s of the
  processor's time. Before the bridge stopped factoring where it has no
  need, 12 were not, in 250 s, and under three seeds of SymPy's shuffle
  13, 12 and 11.
- `bridge/tests/probe_zeros.py`, 6,720 replies on 56 numbers near where a
  function is 0, 1, not real or has no value: every row has 6,476 right,
  10 wrong and 186 refused.
- Whether `10^3000 + 7` or its negative is below 0, above 0, 0, even, odd
  and 15 facts more, 20 in all: with `prime` and `composite` among the
  last none costs a test for primes; by name alone, and under seeds 1, 4
  and 5, two of them cost one, 1.5 s each, and 68 s for a number of 10,000
  digits.

It was not run on a phone.

## Kill criterion

The reading is the count of replies that differ between askings of one
set of requests in fresh processes, one of them in the reverse order.
`make test-bridge` takes it each time it runs (`scripts/one_reply.py`): 61
requests, every worked example and other form of the fixtures, a curve's
heights and marked points, and those whose reply turned on the order or
stand beside one that did, in three processes and in a fourth in the
reverse order. It is 0, and the same requests under SymPy's own shuffle,
seeded, do differ, which that run also holds. Over the 2,000 above it is
0 of 2,000.

If a request is found whose reply differs between two processes with this
in place, the one order has not done what it is for. SymPy's cache is then
emptied as each request starts, at the cost above, and if the reply still
differs this decision is withdrawn for whatever fixes it.
