"""The roots an equation or a matrix has, as they are given: each
substituted back before it is given (check.py), in a stated order.

The real roots come first, from least to greatest, then the others by real
part and then by imaginary part, and a root that is not a number, as for an
equation with a parameter, after those in SymPy's own order. When a root has
no exact form the encoded form can write, as when SymPy writes the real
roots of x³ − 3x + 1 = 0 with the real and imaginary parts of cube roots of
complex numbers, or its exact form is more than MAXIMUM_EXACT operations
long, as each of x⁴ + x + 1 = 0's is, each root is given instead as its
decimal of DIGITS significant digits, every digit of it shown to be right and
checked (check.py), and the result is approximate; but for a root whose real
and imaginary parts are shown to be rational, which stays exact, as 1 does
for x⁵ + x = 2, and is checked as any exact root is. A root that long shows
nothing its decimal does not.

The decimals of the roots of a polynomial with rational coefficients are
worked out from the polynomial (isolate.py) and not from what SymPy writes.
Those of any other equation are the decimals of what SymPy writes
(decimals.py).
"""

import sympy
# solveset without its last step, which leaves out each number at which the
# equation has no value: a polynomial has one at every number.
from sympy.solvers.solveset import _solveset

from . import check, decimals, isolate, write
from .sentences import Failed

DIGITS = 30
# The most operations, as SymPy counts them, in a root given exactly.
MAXIMUM_EXACT = 50
# The same for a root of a factor of the first or second degree with other names in
# it, which has no decimal to give in its place. Those of the lens maker's formula
# solved for n have 53, and those of a/(x − b) + c/(x − d) + f/(x − g) = 0 have 124.
MAXIMUM_OF_NAMES = 150


def of_polynomial(equation, variable):
    """The set solveset gives of the roots of an equation whose sides are
    polynomials in `variable` with numbers for coefficients. solveset itself then
    asks whether the equation has a value at each, which it has, and which did not
    end in 40 s for x³⁰ = √2."""
    of_complex = sympy.Dummy(complex=True)
    return _solveset(equation.xreplace({variable: of_complex}), of_complex, sympy.S.Complexes)


def written(equation, variable):
    """The roots of an equation whose sides differ by a polynomial in `variable`
    over the rationals, or of such a polynomial, as solveset writes them. None
    where it does not write each with roots of numbers, or does not list as many
    as the polynomial has that differ; where one of them is past MAXIMUM_EXACT
    before solveset parts it into a real and an imaginary part, as it is then no
    shorter after, and parting the roots of x⁴ + 3x³ − 4x² − 4x − 4 did not end
    in 30 s; and where one is known to be before it is written (_is_past_exact).

    solveset itself then asks whether the equation has a value at each root,
    which did not end in 30 s for x⁴ + x = 5."""
    of_complex = sympy.Dummy(complex=True)
    equation = equation.xreplace({variable: of_complex})
    difference = equation.lhs - equation.rhs if isinstance(equation, sympy.Equality) else equation
    polynomial = isolate.polynomial(difference, of_complex)
    if polynomial is None:
        return None
    # One term with the variable in it, as in (x + 1)⁷ = 2, is a power that
    # solveset undoes, where `roots` is given what it is multiplied out.
    factors = [factor for factor, _ in polynomial.factor_list()[1]]
    if any(factor.degree() > 2 for factor in factors) \
            and difference.as_independent(of_complex, as_Add=True)[1].is_Add:
        if any(map(_is_past_exact, factors)):
            return None
        all_of_them = sympy.roots(polynomial, cubics=True, quartics=True, quintics=True)
        if polynomial.degree() > sum(all_of_them.values()) \
                or any(sympy.count_ops(root) > MAXIMUM_EXACT for root in all_of_them):
            return None
    found = _solveset(equation, of_complex, sympy.S.Complexes)
    if not isinstance(found, sympy.FiniteSet) or found.has(sympy.CRootOf) \
            or len(found) != sum(factor.degree() for factor in factors):
        return None
    return list(found)


def of_factors(checks, factors, variable):
    """The roots of the polynomials `factors`, no two with one in common, which may
    have other names in them (parameters.py), in order and checked, each with the
    factor it is of. Where they have none and are over the rationals they are those of
    the product of them, and the factor is None. Otherwise each is checked in its own
    polynomial, as `_as_a_power` has it, and the whole is None where SymPy does not
    write each exactly, as many as the degrees say."""
    whole = sympy.Mul(*factors)
    if isolate.polynomial(whole, variable) is not None:
        return dict.fromkeys(given(checks, whole, variable, written(whole, variable)))
    of_root = {}
    for factor in factors:
        power, less = _as_a_power(factor, variable)
        if _is_long(power, variable):
            return None
        found = sympy.solveset(power, variable, sympy.S.Complexes)
        degree = sympy.degree(factor, variable)
        if not isinstance(found, sympy.FiniteSet) or len(found) != degree \
                or not all(exact(root - less, _most(degree)) for root in found):
            return None
        of_root.update({root - less: (factor, power, root) for root in found})
    kept = {}
    for root in ordered(of_root):
        factor, power, moved = of_root[root]
        # c·(x + b)¹⁰ − a, multiplied out, took 2 s to work out at each root.
        checks.root(power, variable, moved)
        kept[root] = factor
    return kept


def _as_a_power(factor, variable):
    """A polynomial whose roots are those of `factor`, each with the second of what
    is given added to it: where that makes it one power of the variable and a number,
    as c·(x + b)³ − a is multiplied out, that is c·x³ − a and b. Otherwise it is the
    same polynomial and 0."""
    whole = sympy.Poly(factor, variable).to_field()
    degree = whole.degree()
    if degree > 2:
        less = whole.nth(degree - 1) / (degree * whole.LC())
        moved = whole.compose(sympy.Poly(variable - less, variable).set_domain(whole.domain))
        if len(moved.terms()) == 2 and moved.nth(0) != 0:
            return sympy.numer(sympy.together(moved.as_expr())), sympy.cancel(less)
    return factor, sympy.S.Zero


def _most(degree):
    """The most operations in a root given of a factor of that degree."""
    return MAXIMUM_OF_NAMES if degree <= 2 else MAXIMUM_EXACT


def _is_long(factor, variable):
    """Whether the coefficients of a polynomial are so long that its roots are not
    looked for. A root of the first or second degree has each of them in it. So has
    one of a cubic or a quartic, most of them twice or more, though those of
    x⁴ + x² + c have c once, and SymPy took over a minute to write some. A power of
    the variable equal to something has no such formula."""
    powers = sympy.Poly(factor, variable).terms()
    degree = powers[0][0][0]
    long = sum(sympy.count_ops(coefficient) for _, coefficient in powers)
    if degree <= 2:
        return long > MAXIMUM_OF_NAMES
    return len(powers) > 2 and long > MAXIMUM_EXACT // 2


def _is_past_exact(factor):
    """Whether a polynomial that does not factor is q(h(x)), as x⁶ − 4x² + 1 is,
    with a root y of q so long that the roots of h(x) = y are past MAXIMUM_EXACT,
    or that SymPy does not write. SymPy writes x with the real and the imaginary
    part of y, each at least twice: those of a square root of y are in its size
    and its angle both. So a y of more than half of MAXIMUM_EXACT is long enough.
    To write x all the same, SymPy asks for signs of what y is made of, which
    took minutes for 2x⁶ + 9x⁴ − 1."""
    outer, *others = factor.decompose()
    if not others:
        return False
    for part in others[:-1]:
        outer = outer.compose(part)
    if _is_past_exact(outer):
        return True
    found = sympy.roots(outer, cubics=True, quartics=True, quintics=True)
    return outer.degree() > sum(found.values()) \
        or any(sympy.count_ops(root) > MAXIMUM_EXACT // 2 for root in found)


def given(checks, difference, variable, found, repeated=False):
    """The roots `found` of `difference` in `variable`, each as often as it
    is listed, in order and checked, all exact, or each a decimal but for
    those whose parts are shown to be rational. The decimals of a polynomial
    over the rationals are those of all its roots, each as many times as it is
    one where they are `repeated`; `found` may be None for such a one alone.
    They are given too where an exact root of one is not shown to be a root, as
    those SymPy writes of x⁸ + 2x⁶ − 2x⁴ + 2x² + 1 are not."""
    polynomial = isolate.polynomial(difference, variable)
    if found is not None and all(map(exact, found)):
        try:
            return [checks.root(difference, variable, root) for root in ordered(found)]
        except Failed:
            if polynomial is None:
                raise
    if polynomial is not None:
        worked = [(decimal, root, shown) for root, decimal, times, shown in isolate.roots(polynomial, DIGITS)
                  for _ in range(times if repeated else 1)]
    elif any(root.free_symbols or not root.is_number for root in found):
        raise Failed("could-not-do-this")
    else:
        worked = [(decimals.decimal(root, DIGITS), decimals.rational_parts(root), None) for root in ordered(found)]
    # In order by their decimals, the exact ones among them: one whose
    # imaginary part is small is not real, and what orders exact roots would
    # take it to be.
    listed = []
    for decimal, root, shown in sorted(worked, key=lambda one: _decimal_order(one[0])):
        if root is not None and _writable(root):
            listed.append(checks.root(difference, variable, root))
        elif shown is None:
            listed.append(checks.decimal_root(difference, variable, decimal))
        else:
            listed.append(checks.decimal_of_a_root(polynomial, shown, decimal))
    return listed


def each_once(found):
    """`found` less each number that is another of them written another way, as
    SymPy lists both ∛(2 + √5) and (1 + √5)/2 where an equation is a product and
    each is a root of one factor. check-failed where two are not told apart and not
    shown to be the same."""
    kept, numbers = [], []
    for root in ordered(found):
        if root.is_number:
            at = sympy.N(root, check.DIGITS)
            near = [other for other, value in numbers if abs(value - at) <= check.TOLERANCE * (1 + abs(at))]
            same = [check.is_small_and_zero(root - other) for other in near]
            if True in same:
                continue
            if None in same:
                raise Failed("check-failed")
            numbers.append((root, at))
        kept.append(root)
    return kept


def _decimal_order(decimal):
    real, imaginary = decimal.as_real_imag()
    return (imaginary != 0, real, imaginary)


def ordered(found):
    """`found` in the order an answer gives them."""
    return sorted(found, key=_order)


def exact(root, most=MAXIMUM_EXACT):
    """Whether `root` is given exactly, and not as a decimal."""
    return sympy.count_ops(root) <= most and _writable(root)


def _writable(root):
    """Whether the encoded form can write `root` exactly."""
    try:
        write.write(root)
    except Failed:
        return False
    return True


def _order(root):
    """The key a root is ordered by, as the docstring above says; SymPy's own
    order breaks a tie. The parts are read from the decimal, as SymPy cannot
    always part a nested radical of complex numbers exactly."""
    if root.free_symbols or not root.is_number:
        return (1, False, 0.0, 0.0, sympy.default_sort_key(root))
    real, imaginary = (float(part) for part in sympy.N(root, DIGITS, chop=True).as_real_imag())
    return (0, imaginary != 0, real, imaginary, sympy.default_sort_key(root))
