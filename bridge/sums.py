"""An infinite sum or product worked out another way than SymPy's.

SymPy sums a series that is not hypergeometric by the Euler–Maclaurin
formula, and stops at the first term that is smaller than what it is
working to. It reads the size of each term from 3 digits of it, and to 3
digits ln(1 + 2⁻³⁰) is 0: so of the sum of ln(1 + 2⁻ⁿ) it gives the first
27 terms, to whatever digits it is asked for, and two workings of its own
agree on every digit of a sum that is wrong from the eighth. A product it
works out as e to the sum of the logarithms, and so the same way.

Here a sum is worked out from its terms as they stand, none read from 3
digits, in the first of three ways that gives it:

- where a term is too small to matter and each of the RUN before it was
  no more than three quarters of the one before, the terms have run out,
  and the sum is those and as many terms again, once every one of those
  too was too small to matter: to within three of the term it ran out
  at. Terms are taken past the first TERMS only while they go on
  shrinking so, or have run out;
- by Levin's u transformation of the first TERMS partial sums, which is
  what the sum would be if what is left after n terms were n times the nth
  term times a polynomial in 1/n. It is taken of all of them and of STEP
  fewer, and stands where the two agree on every digit asked for. The
  transformation adds terms of both signs far larger than what it gives,
  so the terms are worked out to TERMS digits more than are asked for;
- by the Euler–Maclaurin formula with cut-offs that are not SymPy's: the
  first FIRST terms, the integral of what follows them, half the term the
  integral begins at, and corrections from the odd derivatives there until
  one is too small to matter, or they begin to grow, or there have been
  CORRECTIONS: a derivative of a high order takes SymPy long to write
  out. It is not tried where SymPy could not work the integral out in
  digits that can be counted (`_is_tame`).

What is given is held to the digits that are sure by the way that gave
it: the term the sum ran out at; what the two transformations differ by;
or the last correction made and what SymPy says it holds of the integral.
That is a count and no proof: on a term with a logarithm in it, as
1/(n·ln³ n), the transformation claims more digits than it has.

A working by this and one by SymPy mostly stop in different places and
fail in different ways, and what the two agree on is then not the place
either stopped (decimals.py). Not always: of a sum whose terms run out and
come back later than as many terms again, both stop before they do. The
sum of 1/2ⁿ + 1000ⁿ·ln(n + 2)/(n!·e¹⁰⁰⁰), whose terms are largest again
near n = 1000, is 8.909… and is given as 2.000…, as SymPy alone gives it.
"""

import sympy

# The partial sums the transformation is taken of, how many fewer it is
# taken of a second time, the terms whose shrinking shows a sum has run out,
# the digits worked to past those asked for, and the most terms of a sum
# that ends.
TERMS = 80
STEP = 8
RUN = 8
GUARD = 5
LONGEST = 2000
# The terms before the integral, and the most corrections.
FIRST = 2048
CORRECTIONS = 4
# How far along a term is tried before SymPy is given its integral, the
# size past which a number there is too large, or too near 1, for SymPy to
# work out what is made of it, and the digits it is tried to.
FAR = 10**60
WILD = 10**300
PROBED = 320
WAVES = (sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.sec, sympy.csc)


def another(template, digits):
    """The real and the imaginary part of a sum or a product with one
    variable over whole numbers, to `digits` digits or to as many as are
    sure, each a float or 0. NotImplementedError where it is not of that
    shape or nothing of it is sure."""
    if len(template.limits) != 1 or len(template.limits[0]) != 3:
        raise NotImplementedError
    name, low, high = template.limits[0]
    product = isinstance(template, sympy.Product)
    body = sympy.log(template.function) if product else template.function
    if low is sympy.S.NegativeInfinity:
        # Turned about, it runs up; and one with no end either way is two.
        back = body.subs(name, -name)
        pieces = [(back, -high, sympy.oo)] if high is not sympy.oo else \
            [(body, sympy.S.Zero, high), (back, sympy.S.One, sympy.oo)]
    else:
        pieces = [(body, low, high)]
    total, unsure = sympy.S.Zero, sympy.S.Zero
    for piece, start, end in pieces:
        if not start.is_Integer or not (end is sympy.oo or end.is_Integer and end >= start):
            raise NotImplementedError
        found, left = _summed(piece, name, start, end, digits + GUARD)
        total, unsure = total + found, unsure + left
    if product:
        # What is unsure of a logarithm is that part of the number itself.
        total = _number(sympy.exp(total), digits + GUARD)
        unsure = unsure * abs(total)
    return tuple(_held(part, unsure, digits) for part in total.as_real_imag())


def _held(part, unsure, digits):
    """`part` as a float of the digits that `unsure`, the size of what may
    be wrong in it, leaves sure, and of no more than `digits`."""
    if part == 0:
        return sympy.S.Zero
    sure = digits if unsure == 0 else min(
        digits, int(sympy.floor(-sympy.log(unsure / abs(part)) / sympy.log(sympy.Float(10, 30)))))
    if sure < 1:
        raise NotImplementedError
    return sympy.Float(part, sure)


def _summed(body, name, start, end, digits):
    """The sum of `body` for `name` from `start` to `end`, a whole number
    or ∞, to `digits`, and the size of what may be wrong in it."""
    if end is not sympy.oo:
        if end - start >= LONGEST:
            raise NotImplementedError
        return _number(sympy.Add(*[body.subs(name, at) for at in range(start, end + 1)]), digits), sympy.S.Zero
    terms, sums, total, recent = [], [], sympy.S.Zero, []
    small = sympy.Integer(10) ** digits
    # The step the terms ran out at and three of the term there, while
    # every term since has been too small to matter.
    out = None
    for step in range(LONGEST):
        term = _number(body.subs(name, start + step), digits + TERMS)
        shrinking = len(recent) == RUN and term != 0 and all(
            4 * abs(after) <= 3 * abs(before) for before, after in zip(recent, recent[1:] + [term]))
        tiny = 3 * abs(term) * small <= abs(total)
        if out is None and shrinking and tiny:
            out = (step, 3 * abs(term))
        elif out is not None and not tiny:
            out = None
        if out is not None and step >= 2 * out[0]:
            # As many terms again have stayed too small to matter: what is
            # left is taken to be less than three of the term it ran out at.
            return total + term, out[1]
        if step >= TERMS and not shrinking and out is None:
            break
        total, recent = total + term, recent[1 - RUN:] + [term] if RUN > 1 else [term]
        if step < TERMS:
            terms.append(term)
            sums.append(total)
    try:
        best = _by_transformation(terms, sums)
    except NotImplementedError:
        best = None
    if (best is None or best[1] * small > abs(best[0])) and _is_tame(body, name, start + FIRST):
        try:
            other = _by_integral(body, name, start, digits)
        except (ArithmeticError, NotImplementedError, TypeError, ValueError):
            other = None
        if other is not None and (best is None or other[1] < best[1]):
            best = other
    if best is None:
        raise NotImplementedError
    return best


def _by_transformation(terms, sums):
    """The sum whose first terms are `terms`, with partial sums `sums`, by
    Levin's u transformation of them all, and what that differs by from the
    transformation of STEP fewer. Terms that are 0 before any that is not
    are left out; one that is 0 after that has no place in it."""
    first = next((place for place, term in enumerate(terms) if term != 0), len(terms))
    terms, sums = terms[first:], sums[first:]
    if len(terms) <= 2 * STEP:
        raise NotImplementedError
    whole, fewer = _transformed(terms, sums, len(terms) - 1), _transformed(terms, sums, len(terms) - 1 - STEP)
    return whole, abs(whole - fewer)


def _by_integral(body, name, start, digits):
    """The sum of `body` for `name` from `start` on by the Euler–Maclaurin
    formula, to `digits`, and the size of the last correction made, which
    what is left is smaller than while the corrections shrink."""
    first = start + FIRST
    tail = _number(sympy.Integral(body, (name, first, sympy.oo)), digits)
    unsure = sum(abs(part) * sympy.Float(2) ** -part._prec for part in tail.as_real_imag() if part != 0)
    total = tail + _number(sympy.Add(*[body.subs(name, start + step) for step in range(FIRST)])
                           + body.subs(name, first) / 2, digits)
    derivative, last = sympy.diff(body, name), None
    for step in range(1, CORRECTIONS + 1):
        term = _number(-sympy.bernoulli(2 * step) / sympy.factorial(2 * step) * derivative.subs(name, first), digits)
        if last is not None and abs(term) > last:
            # The corrections have begun to grow: the last was the best.
            break
        total, last = total + term, abs(term)
        if last * sympy.Integer(10) ** digits <= abs(total) or step == CORRECTIONS:
            break
        derivative = sympy.diff(derivative, name, 2)
    return total, unsure + last


def _is_tame(body, name, first):
    """Whether SymPy can be given the integral of `body` from `first` on.
    It works the body out far along, and there it takes digits past
    counting over the logarithm of what is 1 but for 2 to the power −x,
    and over the sine of 2 to the power x. So each logarithm in `body` is
    tried at `first` times FAR for what is not within 1/WILD of 1, and each
    sine and the like for what is not past WILD; one that cannot be told,
    as where the digits tried do not tell it from 1, is not tame."""
    far = sympy.Float(first, PROBED) * FAR
    for part in sympy.postorder_traversal(body):
        if isinstance(part, sympy.log):
            off = sympy.N(abs((part.args[0] - 1).subs(name, far)), 15)
            if not isinstance(off, sympy.Float) or off * WILD < 1:
                return False
        if isinstance(part, WAVES):
            size = sympy.N(abs(part.args[0].subs(name, far)), 15)
            if not isinstance(size, sympy.Float) or size > WILD:
                return False
    return True


def _transformed(terms, sums, order):
    """Levin's u transformation, of `order`, of the partial sums `sums` of
    `terms`."""
    over, under = sympy.S.Zero, sympy.S.Zero
    for place in range(order + 1):
        if terms[place] == 0:
            raise NotImplementedError
        weight = (-1) ** place * sympy.binomial(order, place) * sympy.Rational(place + 1, order + 1) ** (order - 1) \
            / ((place + 1) * terms[place])
        over, under = over + weight * sums[place], under + weight
    if under == 0:
        raise NotImplementedError
    return over / under


def _number(value, digits):
    """`value` worked out to `digits`: a float, or a float and one times i.
    NotImplementedError where SymPy does not make it a finite number."""
    found = sympy.N(value, digits)
    if not all(part == 0 or isinstance(part, sympy.Float) and part.is_finite for part in found.as_real_imag()):
        raise NotImplementedError
    return found
