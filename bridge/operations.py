"""The operations of the table in Sources/Operations/OperationTable.swift, by
their identifiers, each from built SymPy objects to a result: its forms and
whether it was checked.

- solve finds every root of an equation over the complex numbers. One root
  is given as `variable = root`, several as a list of those: the real roots
  first, from least to greatest, then the others by real part and then by
  imaginary part, and a root that is not a number, as for an equation with a
  parameter, after those in SymPy's own order. An equation with no root,
  such as |x| = −1, says no-solution; one every number solves, such as
  x = x, says every-number, as do one SymPy has already found true and one
  whose roots are every complex number; any other set, such as a family,
  says cannot-solve. Each root is substituted back before it is given.
- integrate gives an antiderivative with no constant, and differentiates it
  and compares before it is given. One SymPy hands back undone says
  no-antiderivative.
- approximate gives a value that is not rational as a decimal of DIGITS
  significant digits, or of more if more are asked for, and a rational value
  as itself, exact: the app rounds each to the digits it shows
  (ExpressionCore's DecimalForm), so a value is rounded once, in one place.
- A result that fails its check says check-failed and is not given.
- An exact result that is a number but not a rational, such as 2√2, has its
  decimal of DIGITS significant digits as a second form. A rational result
  has none: the app works its decimal out from the exact value.
"""

import sympy

from .sentences import Failed

DIGITS = 30


def _zero(value):
    return sympy.simplify(value) == 0


def _variable(argument):
    if not isinstance(argument, sympy.Symbol):
        raise Failed("arguments-do-not-fit")
    return argument


def _solve(equation, variable):
    variable = _variable(variable)
    # SymPy decides some equations as they are built: x = x is true, and
    # |x| = -1 false.
    if equation is sympy.S.true:
        raise Failed("every-number")
    if equation is sympy.S.false:
        raise Failed("no-solution")
    if not isinstance(equation, sympy.Equality):
        raise Failed("arguments-do-not-fit")
    roots = sympy.solveset(equation, variable, sympy.S.Complexes)
    if roots is sympy.S.EmptySet:
        raise Failed("no-solution")
    if roots == sympy.S.Complexes:
        raise Failed("every-number")
    if not isinstance(roots, sympy.FiniteSet):
        raise Failed("cannot-solve")
    difference = equation.lhs - equation.rhs
    ordered = sorted(roots, key=_order)
    if not all(_zero(difference.subs(variable, root)) for root in ordered):
        raise Failed("check-failed")
    return [sympy.Eq(variable, root) for root in ordered], True


def _order(root):
    """Real roots first, from least to greatest, then the rest by real part
    and then by imaginary part; SymPy's own order breaks a tie. A root whose
    parts are not numbers, as when the equation has a parameter, such as
    ±√a for x² = a, comes after those, in SymPy's own order."""
    real, imaginary = root.as_real_imag()
    if not (real.is_number and imaginary.is_number):
        return (1, False, 0.0, 0.0, sympy.default_sort_key(root))
    real, imaginary = (float(sympy.N(part, DIGITS)) for part in (real, imaginary))
    return (0, imaginary != 0, real, imaginary, sympy.default_sort_key(root))


def _integrate(integrand, variable):
    variable = _variable(variable)
    found = sympy.integrate(integrand, variable)
    if found.has(sympy.Integral):
        raise Failed("no-antiderivative")
    if not _zero(sympy.diff(found, variable) - integrand):
        raise Failed("check-failed")
    return found, True


def _approximate(value, count):
    if not isinstance(count, sympy.Integer) or not 1 <= count <= 1000:
        raise Failed("arguments-do-not-fit")
    if value.is_Rational:
        return value, False
    found = sympy.N(value, max(DIGITS, int(count)))
    if found.has(sympy.zoo, sympy.nan):
        raise Failed("not-defined")
    if found.has(sympy.oo, -sympy.oo):
        raise Failed("not-finite")
    if found.free_symbols or not found.is_number:
        raise Failed("could-not-do-this")
    return found, False


OPERATIONS = {
    "simplify": lambda value: (sympy.simplify(value), False),
    "expand": lambda value: (sympy.expand(value), False),
    "factor": lambda value: (sympy.factor(value), False),
    "solve": _solve,
    "differentiate": lambda value, variable: (sympy.diff(value, _variable(variable)), False),
    "integrate": _integrate,
    "approximate": _approximate,
}
# The count of arguments each takes, as its parameters in the table.
ARGUMENTS = {"simplify": 0, "expand": 0, "factor": 0, "solve": 1, "differentiate": 1, "integrate": 1,
             "approximate": 1}


def work(operation, expression, arguments):
    """The forms of the result of `operation`, each a SymPy object and whether
    it is approximate, and whether the result was checked."""
    if len(arguments) != ARGUMENTS[operation]:
        raise Failed("arguments-do-not-fit")
    found, checked = OPERATIONS[operation](expression, *arguments)
    if operation == "approximate":
        return [(found, not found.is_Rational)], checked
    forms = [(found, False)]
    if isinstance(found, sympy.Expr) and found.is_number and not found.is_Rational and found.is_finite \
            and not found.has(sympy.Float):
        decimal = sympy.N(found, DIGITS)
        if decimal.is_Float:
            forms.append((decimal, True))
    return forms, checked
