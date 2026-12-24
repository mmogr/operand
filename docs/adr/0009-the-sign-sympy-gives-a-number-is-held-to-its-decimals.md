# ADR 0009: The sign SymPy gives a number from 2 digits is held to the number's decimals

- **Status:** Accepted, by the change that closes issue #264.
- **Date:** 2026-12-23
- **Depends on:** [ADR 0003](0003-the-engine-is-sympy-on-embedded-cpython.md)
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The engine is SymPy, pinned at 1.14.0, and the bridge gives what SymPy
gives once its own checks pass. SymPy decides whether a number is above 0
or below it, where no rule of its own for the number's kind settles that,
in `Expr._eval_is_extended_positive_negative` (sympy/core/expr.py): it
works the number out to 2 digits, and answers False to both when those
digits are exactly 0 or are not finite. To 2 digits 0.9999999999 is 1. So
`acosh(1.0000000001)`, about 0.000014, comes to 0 and
`atanh(0.9999999999)`, about 11.86, to an infinity, each is taken to be
neither above 0 nor below it, and SymPy's rules make a real number that is
neither into 0. `simplify` then gives 0, the integral of
`acos(0.9999999999)` is 0, `acos(0.9999999999)·x = 1` has no solution, and
the bridge's check that an answer is right, which asked `simplify` whether
a difference is 0, passed by the same mistake.

Nothing the bridge does after SymPy has answered can be told from a right
answer of 0, and the questions SymPy asks itself on the way are not the
bridge's to list.

## Decision

**The bridge stands in for that function of SymPy's, and for the one by
which it compares two numbers from 2 digits of their difference
(`relational._n2`), as it loads (`bridge/signs.py`), and changes nothing
else of SymPy. SymPy's own answer stands unless the decimals of the number
show another.**

- Where SymPy's own function says nothing, nothing is said.
- Where it says True or False of a number whose 2 digits are of a real
  number, and the decimals of the number show its sign
  (`decimals.sign`), that is what is said: above 0, below it or not real,
  as two workings show 15 digits of with every node of the number held to
  the rule of `bridge/decimals.py`, or 0 where it is shown to be exactly
  0.
- Where the decimals show nothing, SymPy's answer stands. It was first
  decided that nothing be said there of a number that holds a function.
  That lost what SymPy had right: the real part of `acosh(3/10)` is 0 in
  every working, SymPy's 2 digits say so, and without it `√(acosh(0.3)²)`
  did not end. Under that first rule, of 2,000 numbers made in eight
  families (trees of functions, sums that cancel, complex numbers,
  differences of near numbers and zeros), SymPy's wrong sign was put right
  in 19, a wrong one became nothing in 39 and a right one became nothing
  in 41. Under this one, of the same 2,000, a wrong sign is put right in
  19, none of the 1,056 right ones is changed, and 41 wrong ones stand:
  the decimals show nothing of 39, and take 2 for 0 as SymPy's expansion
  of them does, `tanh(atanh(1 − 10⁻¹⁰⁰⁰))` one.
- Where SymPy's 2 digits have an imaginary part, its answer stands too,
  and so it does of a number written with i or with the real or the
  imaginary part of another. SymPy takes such a number for one that is not
  real and goes on by that: told that 1 − atan 3, written with logarithms,
  is below 0, its series of a power does not end, and told that the
  imaginary part of acos(1 + 10⁻⁴⁰) is above 0, its root of a square goes
  on to the logarithm of a number it then works out as 0.
- A number asked of again from inside the working of its own sign, or
  more than 4 deep, or while SymPy is told to work nothing out as it
  builds, has SymPy's answer, whether or not its sign was kept before:
  no reply turns on what an earlier request kept. Only what was shown is
  kept from one request to the next.
- What is not a number, and a number that holds an integral, a sum or a
  product SymPy left undone, are left to SymPy.
- A check that SymPy simplifies a difference to 0 also needs the decimals
  of the difference, at a seeded point in its names, not to show a number
  that is not 0 (`check.simplified_to_zero`). The whole difference is
  worked out first, and its nodes only where that shows a digit; one
  written past 400 operations is not worked out, and SymPy's 0 stands.

## What it costs

The bridge now holds a piece of SymPy's reasoning, which a later SymPy may
change beneath it.

A sign SymPy gives a number costs up to four workings of each node of it
more than it did, to 35, 70, 140 and 280 digits, the later ones only
where the earlier show nothing. That is paid once for a number that shows
a sign, and once a request for one that shows none and was asked first
from no other's working; one asked from inside another's working, or at
which SymPy fails, is not remembered and is worked out each time. Over
ordinary lines the cost is not seen: the times below. It is seen on
numbers at the limits of the functions, where the 2,000 requests below
took 170 s against main's 153.

The workings do not reach as far as their digits: the sign of
`acosh(1 + 10⁻ᵏ)` is shown to k = 125, of `acos(1 − 10⁻ᵏ)` to 126, of
`atanh(1 − 10⁻ᵏ)` to 129 and of `ln(1 + 10⁻ᵏ)` to 144. Past that each is
what SymPy takes it for: `acosh(1 + 10⁻²⁰⁰)` is still simplified to 0.
And a number written with i keeps SymPy's sign, wrong or right:
`√(acosh(0.9999999999)²)` is minus that number in about a third of all
processes here as on main, which is issue #331's.

## Evidence and its scope

In the embedded interpreter, on a Mac, with SymPy's shuffle of the facts it
asks seeded the same before each request on both sides (issue #331):

- `bridge/tests/probe_zeros.py` puts 56 numbers near where a function the
  app has is 0, 1, not real or has no value, at 5 distances, each written
  as a decimal and as a quotient, through 12 requests whose answer is
  known from the number, and works every form of each reply out with none
  of the bridge's code. Of 6,720 replies main gave 6,250 right, 206 wrong
  and 216 refusals; with this decision 6,476 are right, 10 wrong and 186
  refused. The 10 are issue #332, which main has too.
- Of 2,000 requests on numbers at those limits and past them, 107 replies
  differ from main's. 57 are a value in place of a value and 32 a value in
  place of a refusal: of those read, each is main's wrong 0, wrong sign or
  wrong `x = 0` put right, or the same value. 9 are a refusal in place of
  a value main had wrong, and 6 one refusal in place of another. One is a
  refusal of what main answers at some seeds, and 2 stand at the 10 s the
  requests were stopped at, one each way. Of 1,000 numbers made at random
  1 reply differs, and of 2,000 ordinary requests 1.
- Over 30 curves and 58 ordinary lines, each timed three times on each
  side in turn, the median time of a curve's heights is 0.45 ms against
  main's 0.46, of the points marked on it 13.1 ms against 13.2, of a
  line's other forms 2.0 ms on both, and of simplify 2.5 ms against 2.4.
  Integrate `e^(−acos(1/3)x)·cos(asin(1/4)x)·sin x` takes 0.87 s against
  main's 0.92.

It was not run on a phone.


## Kill criterion

`SignsTests.test_sympy_still_takes_these_numbers_for_0_from_2_digits` in
`bridge/tests/test_signs.py`, run by `make test-bridge`, calls SymPy's own
function, kept as `signs.SYMPYS`. When it fails on a
later SymPy, SymPy's way has changed: `probe_zeros.run()` is then run with
SymPy's own back in place, and if it counts no more wrong of its 6,720
than with `bridge/signs.py`, that file is removed.
