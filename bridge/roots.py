"""The roots an equation or a matrix has, as they are given: each
substituted back before it is given (check.py), in a stated order.

The real roots come first, from least to greatest, then the others by real
part and then by imaginary part, and a root that is not a number, as for an
equation with a parameter, after those in SymPy's own order. When a root has
no exact form the encoded form can write, as when SymPy writes the real
roots of x³ − 3x + 1 = 0 with the real and imaginary parts of cube roots of
complex numbers, or its exact form is more than MAXIMUM_EXACT operations
long, as each of x⁴ + x + 1 = 0's is, every root is given instead as its
decimal of DIGITS significant digits, every digit of it shown to be right
(decimals.py), each checked at points, and the result is approximate. A
root that long shows nothing its decimal does not, and substituting it back
can take minutes: for x⁴ + x + 1 = 0 it ran past three.
"""

import sympy

from . import decimals, write
from .sentences import Failed

DIGITS = 30
# The most operations, as SymPy counts them, in a root given exactly.
MAXIMUM_EXACT = 50
# How near a root as SymPy writes it is to the root isolated that it is,
# against that root's size, and the digits the two are worked out to.
NEAR = sympy.Rational(1, 10**20)
NEAR_DIGITS = 50


def given(checks, difference, variable, found):
    """The roots `found` of `difference` in `variable`, each as often as it
    is listed, in order and checked, exact or every one a decimal."""
    found = ordered(found)
    if all(map(exact, found)):
        return [checks.root(difference, variable, root) for root in found]
    if any(root.free_symbols or not root.is_number for root in found):
        raise Failed("could-not-do-this")
    # In order by their decimals: one whose imaginary part is small is not
    # real, and what orders exact roots would take it to be.
    worked = [decimals.decimal(root, DIGITS) for root in _isolated(difference, variable, found)]
    return [checks.decimal_root(difference, variable, decimal) for decimal in sorted(worked, key=_decimal_order)]


def _decimal_order(decimal):
    real, imaginary = decimal.as_real_imag()
    return (imaginary != 0, real, imaginary)


def _isolated(difference, variable, found):
    """`found`, each as the root of the polynomial that SymPy has isolated
    (CRootOf), where `difference` is a polynomial in `variable` over the
    rationals and `found` are all its roots; otherwise as they are. Such a
    root is known to be real or not, where a real one written with cube
    roots of complex numbers is not, and what rounding leaves of its
    imaginary part cannot be told from 0."""
    try:
        polynomial = sympy.Poly(difference, variable, domain="QQ")
    except (sympy.PolynomialError, sympy.CoercionFailed, sympy.GeneratorsError):
        return found
    isolated = polynomial.sqf_part().all_roots(radicals=False)
    near = {root: decimals.worked(root, NEAR_DIGITS) for root in set(found) | set(isolated)}
    matched = {root: min(isolated, key=lambda other: abs(near[root] - near[other])) for root in set(found)}
    if len(set(matched.values())) != len(isolated) or len(matched) != len(isolated) or any(
            abs(near[root] - near[other]) > NEAR * (1 + abs(near[other])) for root, other in matched.items()):
        return found
    return [matched[root] for root in found]


def ordered(found):
    """`found` in the order an answer gives them."""
    return sorted(found, key=_order)


def exact(root):
    """Whether `root` is given exactly, and not as a decimal."""
    return sympy.count_ops(root) <= MAXIMUM_EXACT and _writable(root)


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
