"""Polynomial equations in several unknowns, drawn at random from a seed, two to four unknowns and up to as many solutions as
are given, for the judge in meets.py.

About a third begin with solutions that are drawn: close together, one several times over, at 0, or in pairs that are not
real. Each unknown is made a polynomial in the first that has its numbers there, and the equations are then added to one
another, times polynomials, and the unknowns turned about, so that no equation shows them. The others are drawn term by
term.

Of each kind some are then put inside something larger: a sum, a product or a quotient of the unknowns in place of one, or
beside one more equation that the others make or that goes against them. A number is as it is, or is written as something
that comes to it. A few have a letter in them, a coefficient that is no fraction, or an unknown in a function, which solve
is to say it cannot solve.

Each is a kind, a structure in the encoded form and the unknowns in the order they are asked for.
"""

import itertools
import random
from fractions import Fraction

UNKNOWNS = ("x", "y", "z", "w")
PI = ["constant", "pi"]
NOT_READ = "not to be read"
# The kinds and how many of each there are to one of the last.
KINDS = (("given solutions", 5), ("close together", 5), ("several times over", 5), ("at nothing", 3), ("term by term", 6),
         ("in fractions", 3), ("inside", 7), ("quotients", 6), ("a denominator's 0", 5), ("one more equation", 4),
         ("three unknowns", 5), ("four unknowns", 2), ("no end", 4), ("no solution", 3), ("other numbers", 3),
         ("as typed", 6), (NOT_READ, 3))


# Each with two divisors, and what is a solution but for the one, and but for the other: few that are drawn have both.
DIVIDED = tuple(("a denominator's 0", ["system", *rows], ["x", "y"]) for rows in (
    (["eq", ["div", ["add", ["pow", "x", 2], ["mul", -1, "x"]], "x"], 0],
     ["eq", ["div", ["add", ["pow", "y", 2], ["mul", -1, "y"]], "y"], 0]),
    (["eq", ["div", ["add", ["pow", "x", 2], ["mul", -1, ["pow", "y", 2]]], ["add", "x", ["mul", -1, "y"]]], 2],
     ["eq", ["div", ["add", ["mul", "x", "y"], ["mul", -3, "x"]], "x"], 0]),
    (["eq", ["div", ["add", ["pow", "x", 2], -1], ["add", "x", -1]], "y"],
     ["eq", ["div", ["add", ["pow", "y", 2], ["mul", -3, "y"]], ["add", "y", -3]], ["mul", 5, "x"]])))


def drawn(seed, count):
    """`count` systems of a seed."""
    draws = random.Random(seed)
    names = [name for name, times in KINDS for _ in range(times)]
    return [_Drawn(draws, draws.choice(names)).system() for _ in range(count)]


# A polynomial is a dictionary of how many times each product of the unknowns, by its powers, there is.

def _plus(*those):
    found = {}
    for one in those:
        for powers, times in one.items():
            found[powers] = found.get(powers, 0) + times
    return {powers: times for powers, times in found.items() if times}


def _by(one, other):
    found = {}
    for (first, times), (second, more) in itertools.product(one.items(), other.items()):
        powers = tuple(map(sum, zip(first, second)))
        found[powers] = found.get(powers, 0) + times * more
    return {powers: times for powers, times in found.items() if times}


def _whole(one):
    """A polynomial times what makes its numbers whole."""
    under = 1
    for times in one.values():
        under *= (times * under).denominator
    return {powers: times * under for powers, times in one.items()}


class _Drawn:
    def __init__(self, draws, kind):
        self.draws, self.kind = draws, kind
        self.count = {"three unknowns": 3, "four unknowns": 4}.get(kind, 2 if draws.random() < .85 else 3)
        self.names = list(UNKNOWNS[:self.count])

    def system(self):
        rows = {"as typed": self._as_typed, "quotients": self._quotients, NOT_READ: self._not_to_be_read,
                "a denominator's 0": self._at_a_denominator}.get(self.kind, self._written)()
        self.draws.shuffle(rows)
        names = list(self.names)
        if self.draws.random() < .2:
            self.draws.shuffle(names)
        return self.kind, ["system", *rows] if len(rows) > 1 else rows[0], names

    # What is to be 0.

    def _number(self, most=6):
        return Fraction(self.draws.choice([number for number in range(-most, most + 1) if number]))

    def _of(self, number):
        return {(0,) * self.count: Fraction(number)} if number else {}

    def _unknown(self, place):
        return {tuple(int(at == place) for at in range(self.count)): Fraction(1)}

    def _polynomial(self, degree, few=.5):
        """A polynomial drawn term by term, of a degree."""
        every = [powers for powers in itertools.product(range(degree + 1), repeat=self.count) if sum(powers) <= degree]
        top = self.draws.choice([powers for powers in every if sum(powers) == degree])
        return {powers: self._number() for powers in every if powers == top or self.draws.random() < few}

    def _of_given(self, count):
        """Equations whose solutions are drawn, as few as `count` of them different."""
        draws = self.draws
        first = {Fraction(0) if self.kind == "at nothing" else Fraction(draws.randint(-9, 9), draws.choice((1, 1, 2, 3)))}
        while len(first) < count:
            near = draws.choice(sorted(first))
            first.add(near + draws.choice((-1, 1)) * Fraction(1, 10 ** draws.randint(3, 22)) if self.kind == "close together"
                      else Fraction(draws.randint(-9, 9), draws.choice((1, 1, 2, 3, 7))))
        own, unknown = self._of(1), self._unknown(0)
        for number in sorted(first):
            for _ in range(draws.choice((1, 2, 2, 3)) if self.kind == "several times over" else 1):
                own = _by(own, _plus(unknown, self._of(-number)))
        if draws.random() < .35:
            # And a pair with a root, or that are not real.
            own = _by(own, _plus(_by(unknown, unknown), _by(self._of(draws.randint(-3, 3)), unknown), self._of(self._number(9))))
        found = [own]
        for place in range(1, self.count):
            other = _plus(*(_by(self._of(draws.choice((0, 1, 1, self._number(3)))), one)
                            for one in (unknown, _by(unknown, unknown) if draws.random() < .4 else unknown)),
                          self._of(0 if self.kind == "at nothing" else draws.randint(-3, 3)))
            line = _plus(self._unknown(place), other)
            found.append(_by(line, line) if self.kind == "several times over" and draws.random() < .2 else line)
        # Each times something, added to another, which leaves the solutions as they are.
        for _ in range(draws.randint(0, 2)):
            one, other = draws.sample(range(len(found)), 2)
            found[one] = _plus(found[one], _by(self._polynomial(draws.choice((0, 0, 1))), found[other]))
        return self._turned(found)

    def _turned(self, those):
        """The same with a sum of unknowns in place of one."""
        if self.draws.random() < .5:
            return those
        place, other = self.draws.sample(range(self.count), 2)
        sums = [self._unknown(at) for at in range(self.count)]
        sums[place] = _plus(sums[place], _by(self._of(self._number(2)), sums[other]))
        return [self._put(one, sums) for one in those]

    def _put(self, one, sums):
        found = {}
        for powers, times in one.items():
            made = self._of(times)
            for part, power in zip(sums, powers):
                for _ in range(power):
                    made = _by(made, part)
            found = _plus(found, made)
        return found

    def _equations(self):
        draws, kind = self.draws, self.kind
        if kind in ("given solutions", "close together", "several times over", "at nothing"):
            return self._of_given(draws.randint(2, 4 if self.count == 2 else 3))
        if kind == "three unknowns":
            if draws.random() < .3:
                return self._of_given(draws.randint(2, 4))
            degrees = draws.choice(((1, 2, 2), (1, 1, 3), (2, 2, 2), (1, 2, 3), (2, 2, 2), (2, 3, 2)))
            return [self._polynomial(degree, .3) for degree in degrees]
        if kind == "four unknowns":
            return [self._polynomial(degree, .3) for degree in draws.choice(((1, 1, 2, 2), (1, 2, 2, 2), (2, 2, 2, 2), (1, 1, 1, 3)))]
        if kind == "no end":
            shared = self._polynomial(draws.choice((1, 2)))
            if draws.random() < .4:
                return [self._polynomial(draws.choice((1, 2))) for _ in range(self.count - 1)]
            return [_by(shared, self._polynomial(draws.choice((1, 2)))) for _ in range(self.count)]
        if kind == "no solution":
            found = [self._polynomial(draws.choice((1, 2, 2))) for _ in range(self.count - 1)]
            return found + [_plus(*(_by(self._polynomial(draws.choice((0, 1))), one) for one in found), self._of(self._number()))]
        few = draws.choice((.3, .6, 1))
        degrees = draws.choice(((1, 2), (2, 2), (2, 2), (1, 3), (2, 3), (3, 3), (2, 4), (1, 5), (4, 4), (3, 5), (5, 5)))
        return [self._polynomial(degree if self.count == 2 else min(degree, 2), few)
                for degree in [*degrees, 2, 1][:self.count]]

    # How it is written.

    def _written(self):
        those = self._equations()
        if self.kind == "one more equation" or self.kind != "no end" and self.draws.random() < .06:
            more = _plus(*(_by(self._polynomial(self.draws.choice((0, 1))), one) for one in those))
            if self.draws.random() < .35:
                more = _plus(more, self.draws.choice((self._of(self._number()), self._polynomial(1))))
            those.append(more)
        those = [_whole(one) for one in those]
        if self.kind == "in fractions" or self.kind in ("given solutions", "term by term") and self.draws.random() < .2:
            those = [_by(self._of(Fraction(1, self.draws.choice((2, 3, 7, 10, 100)))), one) for one in those]
        inside = {}
        if self.kind == "inside" or self.draws.random() < .1:
            inside = self._inside()
        return [self._row(one, inside) for one in those]

    def _inside(self):
        """Something larger in place of an unknown, or of two."""
        draws, found = self.draws, {}
        for place in draws.sample(range(self.count), draws.choice((1, 1, 2))):
            own, other = self.names[place], draws.choice([name for name in self.names if name != self.names[place]])
            found[place] = draws.choice((
                ["pow", own, 2], ["add", own, other], ["mul", own, other], ["div", own, other], ["div", 1, own],
                ["add", ["pow", own, 2], ["mul", -1, other]], ["div", own, ["add", other, draws.randint(1, 4)]],
                ["mul", own, ["add", own, -1]], ["add", own, ["div", 1, own]], ["div", ["add", own, 1], ["add", own, -1]],
                ["pow", ["add", own, other], 2], ["mul", ["add", own, 1], ["add", other, -2]], ["div", ["pow", own, 2], own]))
        return found

    def _row(self, one, inside=None):
        """An equation that says a polynomial is 0, with some of it on the right."""
        terms = sorted(one.items(), reverse=True)
        if self.draws.random() < .3:
            self.draws.shuffle(terms)
        moved = [term for term in terms if self.draws.random() < (.6 if not any(term[0]) else .15)]
        return ["eq", self._sum([term for term in terms if term not in moved], inside),
                self._sum([(powers, -times) for powers, times in moved], inside)]

    def _sum(self, terms, inside=None):
        written = [self._term(powers, times, inside or {}) for powers, times in terms]
        return ["add", *written] if len(written) > 1 else written[0] if written else 0

    def _term(self, powers, times, inside):
        parts = []
        for place, power in enumerate(powers):
            name = inside.get(place, self.names[place])
            if power > 1 and self.draws.random() < .06:
                parts += [name] * power
            elif power:
                parts.append(["pow", name, power] if power > 1 else name)
        if times == 1 and parts:
            return ["mul", *parts] if len(parts) > 1 else parts[0]
        number = self._as_written(times)
        return ["mul", number, *parts] if parts else number

    def _as_written(self, number):
        """A number as it is, as a decimal, or as something that comes to it."""
        draws = self.draws
        written = int(number) if number.denominator == 1 else ["div", number.numerator, number.denominator]
        places = next((places for places in range(1, 7) if (number * 10 ** places).denominator == 1), None)
        if places and number.denominator > 1 and draws.random() < .6:
            return ["decimal", int(number * 10 ** places), places]
        if draws.random() < (.5 if self.kind == "other numbers" else .02):
            return draws.choice((
                ["mul", written, ["sqrt", 4], ["div", 1, 2]], ["mul", 2, ["sin", ["div", PI, 6]], written],
                ["add", written, ["ln", 1]], ["mul", written, ["sqrt", 2], ["sqrt", ["div", 1, 2]]],
                ["add", ["log", 100], written, -2], ["mul", written, ["pow", 8, ["div", 1, 3]], ["pow", 2, -1]],
                ["add", written, ["mul", -1, PI], PI], ["mul", ["add", ["sqrt", 3], 1], ["add", ["sqrt", 3], -1], ["div", written, 2]]))
        return written

    # What is put together out of parts.

    def _quotients(self):
        """Sums of quotients of small polynomials."""
        def small(few=.6):
            return self._sum(sorted(_plus(self._polynomial(1, few)).items(), reverse=True))

        def side():
            parts = [self.draws.choice((lambda: ["div", int(self._number()), small()],
                                        lambda: ["div", small(), self.draws.choice(self.names)],
                                        lambda: ["div", self.draws.choice(self.names), small()],
                                        lambda: ["mul", int(self._number()), ["pow", self.draws.choice(self.names), -1]],
                                        lambda: ["div", self.draws.choice(self.names), ["div", *self.draws.sample(self.names, 2)]],
                                        lambda: ["mul", *self.names], small))() for _ in range(self.draws.randint(1, 2))]
            return ["add", *parts] if len(parts) > 1 else parts[0]
        found = [["eq", side(), self.draws.choice((int(self._number()), small()))] for _ in range(self.count)]
        if self.draws.random() < .5:
            found[-1] = self._row(self._polynomial(self.draws.choice((1, 2))))
        return found

    def _at_a_denominator(self):
        """Equations some of whose solutions are where something typed in them divides by 0."""
        those = [_whole(one) for one in self._of_given(self.draws.randint(2, 4))]
        found = [self._row(one) for one in those]
        # A line through one solution or more, as they are drawn by the first unknown: found by trying small ones.
        at = self._some_solution(those)
        times = [self.draws.choice((0, 1, 1, -1, 2)) for _ in self.names]
        times = times if any(times) else [1] * self.count
        line = _plus(*(_by(self._of(by), self._unknown(place)) for place, by in enumerate(times)))
        line = _whole(_plus(line, self._of(-sum(by * number for by, number in zip(times, at))))) if at else line
        under, place = self._sum(sorted(line.items(), reverse=True)), self.draws.randrange(len(found))
        _, left, right = found[place]
        found[place] = self.draws.choice((
            ["eq", ["div", left, under], ["div", right, under]], ["eq", ["add", left, ["div", under, under]], ["add", right, 1]],
            ["eq", ["div", ["add", left, ["mul", -1, right]], under], 0],
            ["eq", ["add", left, ["mul", 0, ["pow", under, -1]]], right], ["eq", ["mul", left, ["pow", under, 0]], right]))
        return found

    def _some_solution(self, those):
        for at in itertools.product([Fraction(number, 2) for number in range(-12, 13)], repeat=self.count):
            if all(sum(times * _raised(at, powers) for powers, times in one.items()) == 0 for one in those):
                return at
        return None

    def _as_typed(self):
        """What a problem in a book comes to."""
        draws = self.draws
        self.names = self.names[:2]
        one, other = self.names
        a, b, c = (draws.randint(1, 30) for _ in range(3))
        square = ["add", ["pow", one, 2], ["pow", other, 2]]
        price = ["decimal", draws.randint(11, 999), draws.choice((1, 2))]
        return draws.choice((
            lambda: [["eq", square, a * a + b * b], ["eq", ["mul", one, other], a * b]],
            lambda: [["eq", ["add", one, other], a], ["eq", ["mul", one, other], b]],
            lambda: [["eq", ["add", ["mul", 2, one], ["mul", 2, other]], 2 * a], ["eq", ["mul", one, other], price]],
            lambda: [["eq", square, a], ["eq", ["add", ["pow", ["add", one, -b], 2], ["pow", other, 2]], c]],
            lambda: [["eq", square, price], ["eq", other, ["add", ["mul", price, one], a]]],
            lambda: [["eq", other, ["add", ["pow", one, 2], ["mul", -b, one], c]], ["eq", other, ["add", ["mul", a, one], -b]]],
            lambda: [["eq", ["add", ["div", 1, one], ["div", 1, other]], ["div", 1, a]], ["eq", ["add", one, other], 4 * a + b]],
            lambda: [["eq", ["mul", one, other], 60 * a], ["eq", ["mul", ["add", one, -b], ["add", other, 1]], 60 * a]],
            lambda: [["eq", ["add", one, ["mul", one, other], ["mul", one, ["pow", other, 2]]], a], ["eq", ["mul", one, other], b]],
            lambda: [["eq", ["mul", 2, one], ["mul", 2, "k", one]], ["eq", other, ["mul", "k", c]], ["eq", ["add", ["pow", one, 2], ["pow", other, 2]], a]]
            if self.names.append("k") is None else None,
            lambda: [["eq", ["add", ["div", ["pow", one, 2], a], ["div", ["pow", other, 2], b]], 1], ["eq", other, ["mul", price, ["pow", one, 2]]]],
            lambda: [["eq", other, ["div", a, one]], ["eq", other, ["add", ["mul", -1, one], b]]]))()

    def _not_to_be_read(self):
        found, place = [self._row(self._polynomial(self.draws.choice((1, 2)))) for _ in self.names], self.draws.randrange(self.count)
        name = self.draws.choice(self.names)
        odd = self.draws.choice((["sin", name], ["sqrt", name], ["pow", 2, name], ["mul", "a", name], ["abs", name], "b",
                                 ["mul", ["sqrt", 2], ["pow", name, 2]], ["ln", name], ["mul", PI, name], ["constant", "e"],
                                 ["pow", name, ["div", 1, 2]], ["div", "a", name]))
        _, left, right = found[place]
        found[place] = ["eq", ["add", left, odd], right] if self.draws.random() < .7 else ["eq", ["mul", left, odd], right]
        return found


def _raised(at, powers):
    found = Fraction(1)
    for number, power in zip(at, powers):
        found *= number ** power
    return found
