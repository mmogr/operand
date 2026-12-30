"""Solves an equation over the real numbers, as solve does when SymPy gives
no finite list of roots over the complex numbers: |x| = 2, which SymPy does
not undo over the complex numbers, gives -2 and 2, and 2ˣ = 8, whose complex
roots have no end, 3.

SymPy's real solver takes every part of an equation as real. Where one is
not, it can miss a real root and not say so: of |√x| = 2 it gives 4 alone,
though √(−4) is 2i, whose size is 2, and of eⁱˣ = 1 it gives 0 alone, though
every multiple of 2π is a root. So it is asked only about an equation each
part of which is real wherever it has a value (`_real`): one that holds
another name, i, a logarithm of what may be negative, or a power of what may
not be positive to an exponent with the variable in it, as (−2)ˣ, is not
solved. Nor is one with a root of the variable in it, even or odd: SymPy's
real solver gives |x|^(2/3) = 4 no root, though ±8 are. Nor is it asked about
an absolute value, as it gives ||x| - 1| = 2 no root: each case of one is
solved in turn (`_by_cases`). What comes of it, a list or no root, is let
stand only when scan.py finds no other root, which shows only that one is
short, and a list only where solve's own method shows as many too
(`operations._in_place_of`).
"""

import sympy

from . import members, rows, scan
from .roots import NUMBERS_FOR_NAMES, is_a_moved_power
from .sentences import Failed

# How SymPy says it has no way to solve an equation, as for |x| = 2 over the
# complex numbers.
NO_WAY = (NotImplementedError, ValueError, TypeError)
# The most absolute values an equation may hold: each doubles the cases.
MOST_SIZES = 5
# The highest degree of a polynomial in the variable or one function of it that SymPy is asked for the roots of: it has
# a formula to the fourth whatever the coefficients are. Of one of numbers alone solve's method has them sooner past
# the third, and past the second where they are not all fractions: (ln x)⁴ + π·ln x = −9 did not end in 20 s, nor did
# x³ + 25x² = ∛3, (ln x)³ + 2(ln x)² = i or 2·(tanh⁻¹ x)³ − π·(tanh⁻¹ x)² − 5·tanh⁻¹ x = ln 3, which take 0.3 s and 0.4 s.
MOST_BY_FORMULA, MOST_OF_FRACTIONS, MOST_OF_NUMBERS = 4, 3, 2
# The functions real wherever they have a value at a real number: those whose record says so (rows.py).
REAL = tuple(function for function, record in rows.RECORDS.items() if record.real)


class TryReals(Exception):
    """No finite list of roots over the complex numbers, so solve is to be
    tried over the real numbers. SymPy `raised` partway if it did, and its
    state is to be put back first."""

    def __init__(self, raised):
        super().__init__()
        self.raised = raised


def roots(equation, typed, variable):
    """The set of real roots of `equation`, solved for a variable SymPy takes
    as real, which no root holds. `typed` is the equation as typed, its
    templates worked out, whose parts are the ones asked about: SymPy may
    have worked √x·√x out as x. A set with no end, of an equation with no
    absolute value, is handed back as SymPy gave it, unchecked, for
    families.py to hold to its own checks."""
    if not _real(typed.lhs, variable) or not _real(typed.rhs, variable):
        raise Failed("cannot-solve")
    real = sympy.Dummy(real=True)
    equation = equation.subs(variable, real)
    try:
        found = _by_cases(equation, real)
    except NO_WAY as error:
        # Said as cannot-solve, once SymPy's state is put back.
        raise NotImplementedError from error
    if isinstance(found, sympy.Set):
        return found
    if found is None or scan.missed(typed, variable, found):
        raise Failed("cannot-solve")
    return sympy.FiniteSet(*map(_plainer, found))


def _by_cases(equation, real):
    """The real roots of `equation`; where SymPy gives no finite list of
    them, the set it gives, or None for an equation with an absolute value.
    An absolute value is what is in it or the negative of that, so
    the equation is solved with each taken as each, and a root is one of
    those at which the equation holds as it stands. SymPy's own way with
    ||x| - 1| = 2 is to say that it has no root."""
    # SymPy decides some as they are built, once the variable is real.
    if equation in (sympy.S.true, sympy.S.false):
        return None if equation is sympy.S.true else []
    sizes = sorted((part for part in equation.atoms(sympy.Abs) if part.has(real)), key=sympy.default_sort_key)
    if len(sizes) > MOST_SIZES:
        return None
    found = set()
    for number in range(2 ** len(sizes)):
        signs = {size: -1 if number >> index & 1 else 1 for index, size in enumerate(sizes)}
        case = _without_sizes(equation, signs)
        if case is sympy.S.false:
            continue
        roots_of_it = sympy.S.Reals if case is sympy.S.true else sympy.solveset(case, real, sympy.S.Reals)
        if roots_of_it is not sympy.S.EmptySet and not isinstance(roots_of_it, sympy.FiniteSet):
            return None if sizes else roots_of_it
        found.update(roots_of_it)
    return [root for root in found if not sizes or _holds(equation.subs(real, root))]


def _without_sizes(part, signs):
    """`part` with each absolute value in `signs` what is in it, times its
    sign."""
    if part in signs:
        return signs[part] * _without_sizes(part.args[0], signs)
    return part.func(*(_without_sizes(item, signs) for item in part.args)) if part.args else part


def _holds(equation):
    """Whether an equation of numbers holds, to 30 digits."""
    if not isinstance(equation, sympy.Equality):
        return equation is sympy.S.true
    left, right = (sympy.N(side, 50) for side in equation.args)
    if not (left.is_finite and right.is_finite):
        return False
    return bool(abs(left - right) <= sympy.Rational(1, 10**30) * (1 + abs(left) + abs(right)))


def may_be_short(equation, variable):
    """Whether a list SymPy gives of the roots of `equation` over the complex
    numbers may lack some: it gives (3/2)ˣ = 9/4 the root 2 alone, though
    they have no end. That is so of an equation with the variable in an
    exponent, as it is in a trigonometric or a hyperbolic function written
    as powers of e, once the factors that are never 0, as eˣ is and as what
    is divided by is, are taken out: x·eˣ = 0 has the one root 0, and
    1/sin x = 0 none."""
    if not isinstance(equation, sympy.Equality):
        return False
    difference = equation.lhs - equation.rhs
    if not any(function.has(variable) for function in difference.atoms(sympy.Function)) \
            and all(power.exp.is_Rational for power in difference.atoms(sympy.Pow) if power.has(variable)):
        # The variable is in no function, and every power it is in is to a
        # whole number or a fraction. Written as a power of e such a power
        # is e^(2·ln y), which SymPy makes y² again when it factors, so the
        # answer below was False, and nothing is factored to find that
        # out: y² = sin(15a − 4), solved for y, was factored with e^(15ia)
        # in it, which took 0.02 s or did not end by the points SymPy drew
        # for it. A power to a name is not such: xᵃ = 2 stays e^(a·ln x),
        # and its roots have no end.
        return False
    difference = sympy.factor(difference.rewrite(sympy.exp))
    return any(power.exp.has(variable) for factor in sympy.Mul.make_args(difference)
               if not _never_zero(factor, variable) for power in factor.atoms(sympy.Pow, sympy.exp))


def is_past_formulas(equation, variable):
    """Whether SymPy is not to be asked for the roots of an equation over the complex numbers, as it would list some
    and leave others out, or not end. Of a polynomial in a function of the variable it has the roots by formula alone,
    and where those are fewer than its degree it gives what comes of them as if they were all: ln(x)⁷ − ln(x)² = 1 has
    seven, and it gives the two of ln(x)² − ln x + 1. So it may be of one with a factor of more than two terms, whatever
    stands beside it, that is past its formulas, in the function or in a power of it, and one of numbers alone is
    solve's method's sooner, and one in the variable itself where the numbers are not all fractions: of fractions
    `roots.written` has them, and of c·(x + b)ⁿ = d the real ones are exact. Nor is a product of numbers alone asked
    of it whose factors are not all in one part, as (x − π)·((sinh⁻¹ x)⁵ − 5) is, which it took a minute of: the
    method has the solutions of each factor. Of a function of an angle it has no list but families without end, which
    are looked for over the real numbers, as cos(x)⁵ = −1/32 has: what SymPy gives there is held to a scan (`roots`)."""
    if not isinstance(equation, sympy.Equality):
        return False
    try:
        above = sympy.fraction(sympy.together(equation.lhs - equation.rhs))[0]
        whole = sympy.Poly(above)
    except sympy.PolynomialError:
        return False
    inside = [part for part in whole.gens if part.has(variable)]
    if not inside or any(isinstance(part, members.WAVES) for part in inside):
        return False
    # A number that is no fraction is a letter of the polynomial too.
    has_names, is_of_fractions = equation.free_symbols != {variable}, len(whole.gens) == len(inside)
    most = MOST_BY_FORMULA if has_names else MOST_OF_FRACTIONS if is_of_fractions and not above.has(sympy.I) \
        else MOST_OF_NUMBERS
    # What it factors into is asked with whole numbers for the others, as it took 1 s of (log₁₀ x + b)⁷ = c with them.
    others = {part: NUMBERS_FOR_NAMES[0](place) for place, part in enumerate(whole.gens) if part not in inside}

    def is_past(factor):
        part, = factor.gens
        powers = {power for power, in factor.monoms()}
        return not (part == variable and (has_names or is_of_fractions)) and len(powers) > 2 \
            and max(powers) > most * (sympy.igcd(0, *powers) if has_names else 1)
    factors = [factor.exclude() for factor, _ in (whole.eval(others) if others else whole).factor_list()[1]]
    if not has_names and len(factors) > 1 and len(inside) > 1 and not above.has(sympy.Abs):
        return True
    return any(len(factor.gens) == 1 and is_past(factor) for factor in factors) \
        and not (inside == [variable] and is_a_moved_power(above, variable))


def _never_zero(factor, variable):
    """Whether `factor` is a power that is 0 at no number."""
    if isinstance(factor, sympy.exp):
        return True
    if not isinstance(factor, sympy.Pow):
        return False
    if factor.exp.is_negative:
        return True
    return _never_zero(factor.base, variable) or not factor.base.has(variable) and factor.base.is_zero is False


def _plainer(root):
    """`root`, or the same number with its logarithms split into those of
    primes, if that is shorter: SymPy gives (1/2)ˣ = 8 the root -ln 8/ln 2,
    which is -3."""
    split = sympy.simplify(sympy.expand_log(root, factor=True))
    return split if sympy.count_ops(split) < sympy.count_ops(root) else root


def _number(part):
    """The value of a part with no variable in it."""
    with sympy.evaluate(True):
        return part.doit()


def _real(part, variable):
    """Whether `part` is real at every real number at which it has a value,
    and holds no root of the variable. False where that is not known."""
    if part == variable:
        return True
    if not part.has(variable):
        return _number(part).is_real is True
    if isinstance(part, (sympy.Add, sympy.Mul)):
        return all(_real(item, variable) for item in part.args)
    if isinstance(part, sympy.Pow):
        if part.exp.has(variable):
            return _positive(part.base, variable) and _real(part.exp, variable)
        return isinstance(_number(part.exp), sympy.Integer) and _real(part.base, variable)
    if isinstance(part, sympy.log):
        return _not_negative(part.args[0], variable)
    return isinstance(part, REAL) and _real(part.args[0], variable)


def _not_negative(part, variable):
    """Whether `part` is real and never below 0. False where not known."""
    if not part.has(variable):
        return _number(part).is_nonnegative is True
    if isinstance(part, (sympy.Add, sympy.Mul)):
        return all(_not_negative(item, variable) for item in part.args)
    if isinstance(part, sympy.Pow) and not part.exp.has(variable):
        return _real(part, variable) and (_number(part.exp) % 2 == 0 or _not_negative(part.base, variable))
    return isinstance(part, sympy.Abs) and _real(part, variable) or _positive(part, variable)


def _positive(part, variable):
    """Whether `part` is real and above 0. False where not known."""
    if not part.has(variable):
        return _number(part).is_positive is True
    if isinstance(part, sympy.Add):
        return all(_not_negative(item, variable) for item in part.args) \
            and any(_positive(item, variable) for item in part.args)
    if isinstance(part, sympy.Mul):
        return all(_positive(item, variable) for item in part.args)
    if isinstance(part, sympy.Pow):
        return _positive(part.base, variable) and _real(part.exp, variable)
    return isinstance(part, (sympy.exp, sympy.cosh)) and _real(part, variable)
