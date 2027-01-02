"""Equations with an unknown matrix, drawn at random from a seed, and composed: the unknown stands alone or inside
products from the left and the right, sums, brackets, multiples and quotients, one in another, on one side or on both.
Each matrix beside it is typed as its entries, or is a sum, a product, a power or an inverse of others, and its entries
are those systems.py draws: whole numbers, roots, letters, numbers that are 0 and do not look it, integrals and so on.

Near half of the matrices have a row that the others make, or that would but for one entry. What such a one is equal to
is as often a matrix that has a solution, which is typed as the other side with a matrix of numbers in the place of the
unknown. A few are not linear, and of a few the sizes do not fit, which solve is to say.

Each is a kind, a structure in the encoded form and what is asked for, as `["matrix-of","X",2,2]`.
"""

import random

from . import systems
from .values import RUNS

X = "X"
NOT_LINEAR, UNFIT = "not linear", "sizes that do not fit"
# The kinds and how many of each there are to one of the last, and what is said of those that are not to be answered.
KINDS = (("whole numbers", 8), ("fractions", 3), ("roots", 4), ("constants", 3), ("hidden zeros", 3), ("letters", 6),
         ("a letter that decides", 6), ("functions of a letter", 3), ("quotients by a letter", 3), ("templates", 3),
         ("decays", 2), ("large", 2), (NOT_LINEAR, 2), (UNFIT, 1))
SAID = {NOT_LINEAR: "cannot-solve", UNFIT: "shapes-do-not-fit"}


def drawn(seed, count):
    """`count` equations of a seed."""
    draws = random.Random(seed)
    names = [name for name, times in KINDS for _ in range(times)]
    return [_Equation(draws, draws.choice(names)).drawn() for _ in range(count)]


class _Equation:
    def __init__(self, draws, kind):
        self.draws, self.kind = draws, kind
        self.some = systems._some(draws, kind, [X])
        self.few, self.sparse = draws.choice((1, 1, .3)), draws.choice((0, 0, .3))
        self.size = (draws.randint(2, 5), draws.randint(1, 5)) if kind == "large" else \
            (draws.choice((1, 2, 2, 2, 2, 3)), draws.choice((1, 2, 2, 2, 3)))

    def drawn(self):
        draws, (rows, columns) = self.draws, self.size
        shape = self._some_size(rows), self._some_size(columns)
        left = self._linear(*shape, 0 if self.kind == "large" else draws.choice((0, 0, 1, 1, 2)))
        way = draws.random()
        if way < .45:
            right = _put(left, self._matrix(rows, columns, "whole numbers"))
            if draws.random() < .3:
                right = self._but_for_one(right, *shape)
        elif way < .7:
            right = self._linear(*shape, draws.choice((0, 0, 1)))
        elif way < .75:
            right = 0
        else:
            right = self._known(*shape, 1)
        if self.kind == NOT_LINEAR:
            other = self._not_linear(*shape)
            left = other if draws.random() < .4 else ["add", left, other]
        elif self.kind == UNFIT:
            right = ["matrix", *([1] * (shape[1] + 1) for _ in range(shape[0]))]
        return self.kind, ["eq", right, left] if draws.random() < .1 else ["eq", left, right], ["matrix-of", X, rows, columns]

    def _some_size(self, count):
        return count if self.draws.random() < .75 else self.draws.randint(1, 3)

    def _entry(self, kind=None):
        kind = kind or (self.kind if self.kind not in ("large", *SAID) else "whole numbers")
        if self.draws.random() < self.sparse:
            return 0
        if kind != "whole numbers" and self.draws.random() > self.few:
            kind = "whole numbers"
        return systems._entry(self.draws, kind, self.some if kind == self.kind else ())

    def _matrix(self, rows, columns, kind=None, is_whole=False):
        """The entries of a matrix. Where not `is_whole`, one of its rows may be made of the others."""
        found = [[self._entry(kind) for _ in range(columns)] for _ in range(rows)]
        if not is_whole and rows > 1 and self.draws.random() < .5:
            times, others = systems._whole(self.draws, 3), self.draws.choice((0, systems._whole(self.draws, 3)))
            made = [systems._plus(systems._times(times, one), systems._times(others, other) if rows > 2 else 0)
                    for one, other in zip(found[0], found[1])]
            if self.kind == "a letter that decides":
                made[self.draws.randrange(columns)] = self._entry(self.kind)
            found[-1] = made
            self.draws.shuffle(found)
        return ["matrix", *found]

    def _known(self, rows, columns, depth):
        """A matrix with no unknown in it."""
        way = self.draws.random()
        if depth and way < .1:
            return ["add", self._known(rows, columns, 0), self._known(rows, columns, 0)]
        if depth and way < .2:
            between = self.draws.randint(1, 3)
            return ["mul", self._known(rows, between, 0), self._known(between, columns, 0)]
        if depth and way < .27:
            return ["mul", self._entry(), self._known(rows, columns, 0)]
        if rows == columns < 4 and depth and way < .34:
            return ["pow", self._known(rows, columns, 0), self.draws.choice((2, 2, 3))]
        if rows == columns < 4 and depth and way < .48:
            return ["pow", self._matrix(rows, columns, is_whole=True), self.draws.choice((-1, -1, -1, -2))]
        return self._matrix(rows, columns)

    def _linear(self, rows, columns, depth):
        """What has the unknown in it, of a size."""
        draws, is_own = self.draws, (rows, columns) == self.size
        way = draws.random()
        if not depth:
            left = self._known(rows, self.size[0], 1) if rows != self.size[0] or way < .7 else None
            right = self._known(self.size[1], columns, 1) if columns != self.size[1] or way > .6 else None
            return _multiplied(left, X, right) if left or right else X
        inside = self._linear(rows, columns, depth - 1)
        if way < .2:
            between = draws.randint(1, 3)
            return _multiplied(self._known(rows, between, 1), self._linear(between, columns, depth - 1))
        if way < .35:
            between = draws.randint(1, 3)
            return _multiplied(self._linear(rows, between, depth - 1), self._known(between, columns, 1))
        if way < .5:
            return ["add", inside, self._known(rows, columns, 1)]
        if way < .6:
            return ["add", self._known(rows, columns, 1), ["mul", -1, inside]]
        if way < .75:
            return ["add", inside, X if is_own else self._linear(rows, columns, 0)]
        if way < .85:
            return ["mul", self._entry() or 2, inside]
        if way < .9:
            return ["div", inside, draws.choice((2, 3, *("ab" if "letter" in self.kind else (5,))))]
        return inside

    def _but_for_one(self, part, rows, columns):
        """The same but for one entry."""
        place = self.draws.randrange(rows), self.draws.randrange(columns)
        return ["add", part, ["matrix", *([int((row, column) == place) for column in range(columns)] for row in range(rows))]]

    def _not_linear(self, rows, columns):
        """What has the unknown in it, of a size, and is not linear in it."""
        own, across = self.size
        if own != across:
            # X·M·X, whatever the size of X is.
            return _multiplied(self._over(rows, own), X, self._over(across, own), X, self._over(across, columns))
        inside = self.draws.choice((["pow", X, 2], ["mul", X, X], ["pow", X, -1], ["mul", X, self._over(own, own), X],
                                    ["pow", ["add", X, self._over(own, own)], 2]))
        if (rows, columns) == self.size and self.draws.random() < .5:
            # Alone, as X·X is: no product of two entries of X is in every entry of it.
            return inside
        return _multiplied(self._over(rows, own), inside, self._over(own, columns))

    def _over(self, rows, columns):
        """A matrix of whole numbers above 0, so that no product with it is 0."""
        return ["matrix", *([self.draws.randint(1, 6) for _ in range(columns)] for _ in range(rows))]


def _multiplied(*parts):
    return ["mul", *(one for part in parts if part is not None
                     for one in (part[1:] if isinstance(part, list) and part[0] == "mul" else [part]))]


def _put(part, matrix):
    """A part with a matrix in the place of the unknown. An integral or a sum may run over a name that is typed as it is."""
    if part == X:
        return matrix
    if isinstance(part, list) and part[0] in RUNS and part[2] == X:
        return part
    return [_put(item, matrix) for item in part] if isinstance(part, list) else part
