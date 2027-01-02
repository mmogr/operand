"""Whether an answer for an unknown matrix is right, by none of the engine's code: each side of an equation is worked out
in the order typed as a matrix of numbers, and what is one entry in each is one equation to the judge of those (ranks.py).

A sum is of matrices of one size, and a product of two whose sizes fit. The number 0 beside a matrix is nothing, as it is
in the app. The power −1 is by elimination, with the largest pivot there is, and there is none where a pivot is 0.
"""

import mpmath as mp

from . import ranks
from .values import NoValue, Unread, Untold, names, value

OF_A_MATRIX, ROW = "matrix-of", "row"


class Unfit(Exception):
    """Sizes that do not fit."""


def judged(asked, argument, reply):
    """The verdict on a decoded reply to a structure asked of `argument`: a list of unknowns, or a matrix by its size."""
    asked = _with_rows(asked)
    if argument[0] != OF_A_MATRIX and not _holds(asked):
        return ranks.judged(asked, argument, reply)
    if "failed" in reply:
        return ranks.Verdict("refused", reply["failed"])
    try:
        return _OfMatrices(asked, argument, reply).verdict()
    except (ranks.False_, Unfit) as wrong:
        return ranks.Verdict("false", "%s" % wrong or "sizes that do not fit are answered", others="others" in reply)
    except Unread as error:
        return ranks.Verdict("unjudged", "%s" % error)


def _with_rows(part):
    """A structure with each row of a matrix in it a list with a head, as every other list in it is."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return part
    return [part[0], *([ROW, *map(_with_rows, item)] if part[0] == "matrix" else _with_rows(item) for item in part[1:])]


def _holds(part):
    return isinstance(part, list) and (part[0] == "matrix" or any(map(_holds, part[1:])))


class _OfMatrices(ranks._Judge):
    """The judge of equations of matrices. The entries of the unknown one are unknowns by the names X 0 0, X 0 1 and so on."""

    def __init__(self, asked, argument, reply):
        self.name, self.size = (argument[1], argument[2:]) if argument[0] == OF_A_MATRIX else (None, None)
        super().__init__(asked, argument if self.name is None else
                         ["%s %d %d" % (self.name, row, column) for row in range(self.size[0]) for column in range(self.size[1])], reply)
        self.letters = [name for name in self.letters if name != self.name]
        # A matrix is no number, and is given with each entry left free.
        self.has_every_number = self.name is None
        self.inverted = [base for row in self.rows for base in _inverted(row)]

    def _apart(self, row, numbers):
        if self.name is not None and self.unknowns[0] in numbers:
            numbers = {**numbers, self.name: [[numbers["%s %d %d" % (self.name, row, column)] for column in range(self.size[1])]
                                              for row in range(self.size[0])]}
        left, right = (comes_to(side, numbers) for side in row[1:])
        if not isinstance(left, list) and not isinstance(right, list):
            return [(left, right)]
        if not isinstance(left, list) or not isinstance(right, list):
            left, right = _summed([left, right], [1, 0]), _summed([left, right], [0, 1])
        if [len(left), len(left[0])] != [len(right), len(right[0])]:
            raise Unfit
        return [pair for one, other in zip(left, right) for pair in zip(one, other)]

    def _values(self, form):
        if self.name is None:
            return super()._values(form)
        if form[:2] != ["eq", self.name] or not isinstance(form[2], list) or form[2][0] != "matrix":
            raise ranks.False_("not a value for the matrix")
        rows = form[2][1:]
        if [len(rows)] + [len(row) for row in rows] != [self.size[0]] + [self.size[1]] * self.size[0]:
            raise ranks.False_("a matrix of another size")
        return [entry for row in rows for entry in row]

    def _under(self, at, size):
        found = mp.mpf(1)
        for base in self.inverted:
            found *= ranks._determinant(comes_to(base, at))
        return found ** size


def _inverted(part):
    """Each matrix that is raised to a power below 0, as often as it is."""
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return []
    here = [part[1]] * -part[2] if part[0] == "pow" and _holds(part[1]) and isinstance(part[2], int) and part[2] < 0 else []
    return here + [base for item in part[1:] for base in _inverted(item)]


def comes_to(part, at):
    """What a part is at numbers for the names in it: a number, or the rows of a matrix, which a name may stand for."""
    if isinstance(part, str) and isinstance(at.get(part), list):
        return at[part]
    if not isinstance(part, list) or part[0] in ("constant", "decimal") or not _has_one(part, at):
        return value(part, at)
    head, *parts = part
    if head == "matrix":
        return [[value(entry, at) for entry in row[1:]] for row in parts]
    if head == "add":
        those = [comes_to(item, at) for item in parts]
        return _summed(those, [1] * len(those))
    if head == "mul":
        found = comes_to(parts[0], at)
        for item in parts[1:]:
            found = _multiplied(found, comes_to(item, at))
        return found
    if head == "div" and not _has_one(parts[1], at):
        return _multiplied(comes_to(parts[0], at), value(["div", 1, parts[1]], at))
    if head == "pow" and isinstance(parts[1], int):
        base = comes_to(parts[0], at)
        if len(base) != len(base[0]):
            raise Unfit
        found = [[mp.mpc(row == column) for column in range(len(base))] for row in range(len(base))]
        for _ in range(abs(parts[1])):
            found = _multiplied(found, base if parts[1] > 0 else _inverse(base))
        return found
    raise Unread(head)


def _has_one(part, at):
    """Whether a matrix is in a part, or a name that stands for one."""
    return _holds(part) or any(isinstance(at.get(name), list) for name in names(part))


def _summed(those, times):
    tables = [one for one in those if isinstance(one, list)]
    if any(not isinstance(one, list) and one != 0 for one in those) or len({(len(one), len(one[0])) for one in tables}) > 1:
        raise Unfit
    return [[mp.fsum(count * one[row][column] for count, one in zip(times, those) if isinstance(one, list))
             for column in range(len(tables[0][0]))] for row in range(len(tables[0]))]


def _multiplied(one, other):
    if not isinstance(one, list) and not isinstance(other, list):
        return one * other
    if not isinstance(one, list) or not isinstance(other, list):
        times, table = (other, one) if isinstance(one, list) else (one, other)
        return [[times * entry for entry in row] for row in table]
    if len(one[0]) != len(other):
        raise Unfit
    return [[mp.fsum(times * row[column] for times, row in zip(line, other)) for column in range(len(other[0]))] for line in one]


def _inverse(table):
    size, rows = len(table), [[*row, *(mp.mpc(place == own) for place in range(len(table)))] for own, row in enumerate(table)]
    most = max(abs(entry) for row in table for entry in row) or 1
    for column in range(size):
        place = max(range(column, size), key=lambda row, at=column: abs(rows[row][at]))
        pivot = abs(rows[place][column]) / most
        if pivot <= ranks.NOTHING:
            raise NoValue("a matrix with no inverse")
        if pivot < ranks.SOMETHING:
            raise Untold("whether a matrix has an inverse")
        rows[place], rows[column] = rows[column], [entry / rows[place][column] for entry in rows[place]]
        for row in range(size):
            if row != column:
                times = rows[row][column]
                rows[row] = [entry - times * beside for entry, beside in zip(rows[row], rows[column])]
    return [row[size:] for row in rows]
