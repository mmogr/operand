"""The operations of the table on a matrix, each from a built matrix to a
result.

- determinant, inverse and eigenvalues take a square matrix; anything else
  says not-square. transpose and row-reduce take a matrix of any shape.
  What is not a matrix says arguments-do-not-fit.
- inverse of a matrix whose determinant is zero says no-inverse.
- row-reduce gives the reduced row echelon form.
- inverse and row-reduce use a determinant or a pivot only once it is shown
  not to be zero, as eliminate.py says.
- eigenvalues finds the roots as solve does, of each factor of the
  characteristic polynomial with no repeated root, so they have the forms
  solve gives. It gives each eigenvalue as often as its algebraic multiplicity,
  one alone, several as a list, each a root of the characteristic polynomial
  substituted back, in the order and the form roots.py gives roots.

A sum, a product or a power of matrices is the ordinary operation's
(build.py); sizes that do not fit it say shapes-do-not-fit, a power of a
matrix that is not square not-square, and a negative power of one with no
inverse no-inverse.
"""

import sympy

from . import eliminate, isolate, roots
from .sentences import Failed


def _matrix(value):
    if not isinstance(value, sympy.MatrixBase):
        raise Failed("arguments-do-not-fit")
    return value


def _square(value):
    if not _matrix(value).is_square:
        raise Failed("not-square")
    return value


def _roots(value, polynomial):
    """The eigenvalues, each as often as its multiplicity, in the form
    solveset gives a root, which SymPy can simplify once substituted back;
    or, when it does not give every one, in the form eigenvals does. None for
    a polynomial over the rationals whose roots are not all written
    (roots.written)."""
    parts = [(polynomial, 1)] if polynomial.domain.is_EX else polynomial.sqf_list()[1]
    over_rationals = isolate.polynomial(polynomial.as_expr(), polynomial.gen) is not None
    found = []
    for part, count in parts:
        if over_rationals:
            some = roots.written(part.as_expr(), part.gen)
            if some is None:
                return None
        else:
            some = sympy.solveset(part.as_expr(), part.gen, sympy.S.Complexes)
            if not isinstance(some, sympy.FiniteSet) or len(some) != part.degree():
                return [eigenvalue for eigenvalue, times in value.eigenvals().items() for _ in range(times)]
        found += [root for root in some for _ in range(count)]
    return found


def _eigenvalues(checks, value):
    polynomial = _square(value).charpoly()
    found = _roots(value, polynomial)
    given = roots.given(checks, polynomial.as_expr(), polynomial.gen, found, repeated=True)
    return given if len(given) > 1 else given[0]


OPERATIONS = {
    "determinant": lambda _, value: eliminate.determinant(_square(value)),
    "inverse": lambda _, value: eliminate.inverse(_square(value)),
    "transpose": lambda _, value: _matrix(value).T,
    "eigenvalues": _eigenvalues,
    "row-reduce": lambda _, value: eliminate.reduced(_matrix(value)),
}
