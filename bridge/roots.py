"""The roots an equation or a matrix has, as they are given: each
substituted back before it is given (check.py), in a stated order.

The real roots come first, from least to greatest, then the others by real
part and then by imaginary part, and a root that is not a number, as for an
equation with a parameter, after those in SymPy's own order. When a root has
no exact form the encoded form can write, as when SymPy writes the real
roots of x³ − 3x + 1 = 0 with the real and imaginary parts of cube roots of
complex numbers, or its exact form is more than MAXIMUM_EXACT operations
long, as each of x⁴ + x + 1 = 0's is, every root is given instead as its
decimal of DIGITS significant digits, each checked at points, and the result
is approximate. A root that long shows nothing its decimal does not, and
substituting it back can take minutes: for x⁴ + x + 1 = 0 it ran past three.
"""

import sympy

from . import write
from .sentences import Failed

DIGITS = 30
# The most operations, as SymPy counts them, in a root given exactly.
MAXIMUM_EXACT = 50


def given(checks, difference, variable, found):
    """The roots `found` of `difference` in `variable`, each as often as it
    is listed, in order and checked, exact or every one a decimal."""
    found = ordered(found)
    if all(map(exact, found)):
        return [checks.root(difference, variable, root) for root in found]
    decimals = [sympy.N(root, DIGITS, chop=True) for root in found]
    if any(decimal.free_symbols or not decimal.is_number for decimal in decimals):
        raise Failed("could-not-do-this")
    return [checks.decimal_root(difference, variable, decimal) for decimal in decimals]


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
