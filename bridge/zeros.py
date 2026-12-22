"""Shows that an equation has no solution that is not real, so that a list of
its real solutions is a list of them all. SymPy's giving the same set over
the complex numbers is no proof, and where this cannot show it, the answer
says that it lists the real solutions only.

The difference of the two sides is put over one denominator and factored,
which SymPy does, and the result is held to the difference as typed at
samples.py's numbers, real and complex. A solution is then a zero of one of
the factors above the line, and each factor is one whose zeros are all real:

- a number, or a power of e, which has none;
- the variable times a real number, plus another, and any polynomial with
  rational coefficients that has as many real roots as its degree;
- sin u − c or cos u − c, for a real c from −1 to 1, and tan u − c or
  cot u − c, for any real c, where u is the variable times a real number,
  plus another: sin(a + bi) is sin a·cosh b + i·cos a·sinh b, which is real
  and no more than 1 in size only when b is 0, and tan z is a real c only
  when e^(2iz), which is (1 + ic)/(1 − ic), has size 1.

A power of a factor has the zeros of the factor.
"""

import sympy

from . import members, samples
from .sentences import Failed


def all_real(difference, variable):
    """Whether every complex number at which `difference`, built as typed,
    is 0 is shown to be real."""
    with sympy.evaluate(True):
        factored = sympy.factor(sympy.together(difference.doit()))
    if not samples.always_equal(sympy.Eq(difference, factored, evaluate=False), variable):
        return False
    above, _ = sympy.fraction(factored)
    return all(_only_real(factor, variable) for factor in sympy.Mul.make_args(above))


def _only_real(factor, variable):
    """Whether `factor` is 0 at real numbers alone. False where not known."""
    if not factor.has(variable):
        return factor.is_zero is False
    if isinstance(factor, sympy.exp):
        return True
    if isinstance(factor, sympy.Pow):
        return factor.exp.is_positive is True and _only_real(factor.base, variable)
    if factor.is_polynomial(variable):
        return _real_roots_only(factor, variable)
    level, rest = factor.as_independent(variable, as_Add=True)
    times, wave = rest.as_independent(variable, as_Add=False)
    if not isinstance(wave, (sympy.sin, sympy.cos, sympy.tan, sympy.cot)):
        return False
    try:
        members.rate(wave.args[0], variable)
    except Failed:
        return False
    level = -level / times
    if level.is_real is not True:
        return False
    return isinstance(wave, (sympy.tan, sympy.cot)) or (1 - abs(level)).is_nonnegative is True


def _real_roots_only(factor, variable):
    line = sympy.Poly(factor, variable)
    if not all(part.is_real for part in line.all_coeffs()):
        return False
    if line.degree() == 1:
        return True
    try:
        return line.count_roots() == line.degree()
    except (sympy.PolynomialError, sympy.DomainError, NotImplementedError, ValueError, TypeError):
        return False
