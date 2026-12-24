# ADR 0011: SymPy makes no power or factorial that takes long to make

- **Status:** Accepted, by the change that closes issue #280.
- **Date:** 2026-12-24
- **Depends on:** [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The engine is SymPy, pinned at 1.14.0. SymPy works a power of a whole
number or a fraction, and a factorial, out exactly, whatever its size:
1.000001 to the power 10⁸ is a fraction of 600 million digits, made in one
multiplication before anything looks at how large it is. The bridge looked
at the size of a result only once SymPy had made it, so such a request did
not end, and where the number was made in one step a cancel waited for
that step.

A check as a request is built does not cover it: SymPy makes powers while
it works, as when a number is put for x in x¹⁰⁰⁰⁰⁰⁰⁰⁰, or a product is
worked out.

There are two bounds here and they are not one. What is written back is
held to what the app reads, where it is written: 2,000,000 bytes of a
reply, and 99,999 places of a decimal. What SymPy may hold on the way is
another thing. It holds 5000! and 2⁴⁰⁰⁰⁰ in no time, and a quotient of
two such is an ordinary answer: with the bound on what is made put at the
10,000 digits of the app's own arithmetic, 371 of 2,100 random requests
that were answered were refused.

## Decision

**The bridge stands in for the four functions by which SymPy makes these
numbers, as it loads (`bridge/sizes.py`), and changes nothing else of what
SymPy answers:** `Integer._eval_power`, `Rational._eval_power`,
`factorial.eval` and `gamma.eval`.

- The bits of the result are counted from those of the base and the
  exponent, and nothing is worked out to count them. Where the count is
  more than 5,000,000 for a whole number, or 2,000,000 for a power that is
  not whole, the function raises, and the request says it is too large.
  Otherwise it is SymPy's own. The bound is on the count: a power's is
  never under its bits by more than one and is over by less than a
  twenty-fifth, so 3 to the power 3,100,000, of 4,913,384 bits, is
  refused; a factorial's is within a twentieth of its bits either way, and
  294,117!, the largest made, has 4,918,628 bits. Γ of a whole number and
  a half, which SymPy makes one odd number at a time, is made only up to
  20,000½.
- A power that is not whole has the lower bound for what is done with it
  next. To add two fractions SymPy takes the largest whole number that
  goes into both denominators, in one step a cancel cannot stop: 5 s for
  fractions of 1,000,000 and 2,000,000 bits, 21 s for two of twice that.
  Whole numbers are added in no time, so they may be made larger, and a
  quotient of factorials of a few hundred thousand is an exact answer.
- As a request is built, such a power or factorial is refused before SymPy
  is given it, but for Approximate. There a power of a number above 0, and
  the factorial of a whole number under 2⁶⁴, is held as it is written and
  worked out in decimals alone, by the rule every decimal is held to: two
  workings that must agree (`bridge/decimals.py`). Approximate holds any
  power past 2,000,000, whole or not: a quotient of two whole powers that
  share no factor is as slow to make as a sum of fractions, 16 s for
  `3^3000000/2^4700000`, and its decimal takes none of that. A factorial
  it holds only past 5,000,000, as a factorial over factorials is made at
  once and is a whole number. What is held is a
  number for arithmetic only. A function of it, a power to it, and a sum,
  a product or an integral over it are refused, but its logarithm, which
  is its exponent times the logarithm of its base.
- A sum with a held number in it is used only once its decimals show
  where it stands to 0, in one of two cases. One that is real: which side
  of 0 it is on (`signs.sign`, ADR 0009). One that is not real, or is
  written with i, has no side to show: that it is not 0, each part by its
  own digits (`decimals.is_told_from_0`). Where they show neither, as of
  two held numbers that are equal, with i beside them or without, the
  request says the engine could not do it, before SymPy can cancel the
  sum, divide by it or take a root of it. So no held sum is 0 unseen, and
  the odd root of one below 0 is real.
- SymPy makes the float of a fraction through mpmath, which takes the
  noughts off the end of a long numerator or denominator 8 bits at a time,
  moving the whole number each time: 2.4 s for 1 over the square of
  100,000!. `sizes.fraction` stands in for that in both places SymPy calls
  it, and gives the same float by one division.

## What it costs

The bridge now holds how SymPy makes a power, which a later SymPy may
change beneath it. A whole number of up to 5,000,000 bits is made, and
takes up to 0.8 s that a cancel cannot stop. A square counts as any power
does, so the square of a whole number of more than 2,500,000 bits is
refused. A product of numbers that are each under the bound is not looked
at, nor is a sum: two fractions each under their bound can still take 5 s
to add. Past the bound an exact answer is refused that SymPy would have
given in a second or more: of 240 requests whose powers and factorials
have from 0.5 to 8 million bits, each with a short answer, 32 are refused
that main answers, in 1.2 s at the median and 16 s at the most. Main does
not answer 38 of the 240 in 12 s, of which 19 are answered here, and the
240 take 76 s here and 983 s on main.

## Evidence and its scope

In the embedded interpreter, on a Mac that was doing other work, by the
bits of the result:

| bits | a power of 3 | a power of 1.000001 | a factorial |
| --- | --- | --- | --- |
| 2,000,000 | 0.13 s | 0.22 s | 0.20 s (131,071!) |
| 5,000,000 | 0.42 s | 0.83 s | 0.70 s (300,000!) |
| 8,000,000 | 0.96 s | 1.87 s | 1.64 s (460,000!) |
| 10,000,000 | 1.48 s | 2.38 s | 2.23 s (555,555!) |

A power of 3 of 50,000,000 bits took 15 s. Γ(20000½) took 0.15 s,
Γ(50000½) a second and Γ(131071½) six. The float of 12,000 long fractions,
rounded each way SymPy asks, is the one mpmath gives. Simplify of `1.000001^1000000`, of `10000000!` and of
1.000001 put for x in `x^100000000` are refused in under 10 milliseconds,
and Approximate of `1.000001^100000000` gives its decimal in under 10.
`bridge/tests/test_sizes.py` holds each to 2 seconds of the processor's
time. It was not run on a phone, which is slower.

## Kill criterion

`SizesTests.test_sympy_still_makes_these_by_the_functions_stood_in_for` in
`bridge/tests/test_sizes.py`, run by `make test-bridge`, counts the calls
SymPy makes to the four functions for a power of a whole number, of a
fraction, one made by a substitution, a factorial, and Γ of a whole number
and of a half. When it fails on a
later SymPy, SymPy makes them another way: `bridge/sizes.py` is then put
where that way is, or, if
`SizesTests.test_one_that_sympy_would_make_while_it_works_is_refused`
passes with SymPy's own functions back in place, removed. The bound is
lowered if a whole number of 5,000,000 bits takes a phone more than two
seconds to make:
`SizesTests.test_what_is_made_at_the_bound_takes_under_a_second_or_so`
times one, and that time on a phone is the reading.
