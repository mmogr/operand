"""The keys of the table of sentences in Sources/EngineInterface/Sentence.swift
that the bridge names, and the one way a failure leaves it: by a key. An
exception's message and its traceback never do.
"""

import sympy
from sympy.matrices.exceptions import NonInvertibleMatrixError, NonSquareMatrixError, ShapeError

from . import sizes

# Every key the bridge can give. bridge/tests/test_fixture.py holds each to
# a key of the table, through fixtures/expressions.json.
KEYS = (
    "could-not-do-this", "too-large", "arguments-do-not-fit", "no-solution", "no-real-solution",
    "every-number", "cannot-solve", "no-end-of-solutions",
    "no-antiderivative", "check-failed", "not-defined", "not-finite", "not-rational",
    "limit-does-not-exist", "does-not-converge", "no-series", "no-inverse", "not-square", "shapes-do-not-fit",
    "cannot-be-sampled", "cannot-be-marked",
)


# What an operation says when SymPy has no way to do it.
CANNOT = {"solve": "cannot-solve", "integrate": "no-antiderivative", "partial-fractions": "not-rational",
          "series": "no-series"}


class Failed(Exception):
    """A request that has no result, and the key of the sentence that says
    why. Of an equation with letters in it that has no solution, or that every
    number solves, `needs` is what that is under (stands.Needs), or None where that is not told."""

    def __init__(self, key, needs=None):
        if key not in KEYS:
            raise ValueError("not a key the bridge gives: %s" % key)
        super().__init__(key)
        self.key, self.needs = key, needs


def key(error, operation):
    """The key an exception raised while working `operation` out is said by.
    A cancel, which arrives as KeyboardInterrupt, is not an Exception and is
    never caught here."""
    if isinstance(error, Failed):
        return error.key
    if isinstance(error, ZeroDivisionError):
        return "not-defined"
    # A matrix's own errors, from the ordinary operations on matrices.
    if isinstance(error, NonInvertibleMatrixError):
        return "no-inverse"
    if isinstance(error, NonSquareMatrixError):
        return "not-square"
    if isinstance(error, ShapeError):
        return "shapes-do-not-fit"
    if isinstance(error, (RecursionError, MemoryError, OverflowError, sizes.TooLarge)):
        return "too-large"
    if isinstance(error, (NotImplementedError, sympy.PolynomialError, sympy.PoleError)):
        return CANNOT.get(operation, "could-not-do-this")
    return "could-not-do-this"
