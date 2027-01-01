"""The exact forms of the points marked on a curve: which are found, that a
wrong answer is never put in, made on purpose, and that each is held to be a
point by values of 80 digits close by it."""

import json
import unittest

import sympy

from bridge import bounds, points, solved
from bridge.tests import replies
from bridge.coding import Name

from .test_bounds import Chance, drawn
from .test_points import EXP, PLACES, SQUARE, Held, coordinate, request
from .test_sample import named

LESS_TWO = ["add", SQUARE, -2]
ROOT_TWO = sympy.sqrt(2)


def asked(structure, kind, places=PLACES):
    """The points of a kind, each as its kinds, place and height, or the
    sentence said."""
    data = request(structure, places)[:-1] + (',"solved":"%s"}' % kind).encode("utf-8")
    reply = json.loads(replies.reply(data))
    return reply.get("failed") or [
        ("+".join(point["kinds"]), coordinate(point["across"]), coordinate(point["height"]))
        for point in reply["points"]]


class SolvedTests(Held):
    def assertRoots(self, structure, *expected):
        self.assertEqual(asked(structure, "roots"), [("root", across, "0") for across in expected], structure)

    def assertTurns(self, structure, *expected):
        self.assertEqual(asked(structure, "turns"), list(expected), structure)

    def test_a_root_is_given_in_its_exact_form(self):
        self.assertRoots(LESS_TWO, "-sqrt(2)", "sqrt(2)")
        self.assertRoots(["sin", "x"], "0", "pi")
        self.assertRoots(["add", ["pow", EXP, "x"], -3], "log(3)")
        self.assertRoots(["root", LESS_TWO, 3], "-sqrt(2)", "sqrt(2)")
        self.assertRoots(["mul", ["abs", "x"], LESS_TWO], "-sqrt(2)", "0", "sqrt(2)")
        self.assertRoots(["add", ["pow", "x", 4], ["mul", -3, SQUARE], 1], "-sqrt(5)/2 - 1/2", "1/2 - sqrt(5)/2",
                         "-1/2 + sqrt(5)/2", "1/2 + sqrt(5)/2")

    def test_a_turning_point_is_given_in_its_exact_form_with_its_height(self):
        self.assertTurns(["add", ["pow", "x", 3], ["mul", -1, "x"]], ("maximum", "-sqrt(3)/3", "2*sqrt(3)/9"),
                         ("minimum", "sqrt(3)/3", "-2*sqrt(3)/9"))
        self.assertTurns(["sin", "x"], ("minimum", "-pi/2", "-1"), ("maximum", "pi/2", "1"))
        self.assertTurns(["pow", "x", "x"], ("minimum", "exp(-1)", "exp(-exp(-1))"))
        self.assertTurns(["mul", "x", ["pow", EXP, ["mul", -1, SQUARE]]],
                         ("minimum", "-sqrt(2)/2", "-sqrt(2)*exp(-1/2)/2"),
                         ("maximum", "sqrt(2)/2", "sqrt(2)*exp(-1/2)/2"))
        # At a corner, whose height is not 0.
        self.assertTurns(["add", ["abs", LESS_TWO], "x"], ("minimum", "-sqrt(2)", "-sqrt(2)"), ("maximum", "1/2", "9/4"),
                         ("minimum", "sqrt(2)", "sqrt(2)"))

    def test_a_turning_point_is_a_root_once_its_height_is_shown_to_be_0(self):
        for structure in (["pow", LESS_TWO, 2], ["abs", LESS_TWO]):
            self.assertRoots(structure)
            self.assertTurns(structure, ("root+minimum", "-sqrt(2)", "0"),
                             ("maximum", "0", "4" if structure[0] == "pow" else "2"), ("root+minimum", "sqrt(2)", "0"))
        # And not where it is only small.
        found = asked(["add", ["pow", LESS_TWO, 2], ["decimal", 1, 99]], "turns")
        self.assertEqual([kind for kind, _, _ in found], ["minimum", "maximum", "minimum"])
        self.assertNotIn("0", [height for _, _, height in found])

    def test_a_point_solve_has_no_form_for_stays_a_decimal(self):
        self.assertRoots(["add", ["cos", "x"], ["mul", -1, "x"]], "≈0.7390851332")
        self.assertRoots(["add", ["pow", "x", 3], ["mul", -3, "x"], 1], "≈-1.8793852416", "≈0.3472963553",
                         "≈1.5320888862")

    def test_one_point_solve_raises_for_leaves_the_others_theirs(self):
        # SymPy raises a KeyError over where the slope is 0, and the corners
        # are at the roots of x² − 2.
        wave = ["csc", ["cosh", "x"]]
        with self.assertRaises(KeyError):
            sympy.solveset(sympy.csc(sympy.cosh(sympy.Symbol("x"))), sympy.Symbol("x"), sympy.S.Complexes)
        found = [across for _, across, _ in asked(["mul", ["abs", LESS_TWO], wave], "turns")]
        self.assertEqual([across for across in found if "≈" not in across], ["-sqrt(2)", "0", "sqrt(2)"])
        self.assertGreater(len(found), 5)

    def test_only_the_kind_asked_for_is_given_and_every_place_is_looked_in(self):
        self.assertRoots(["pow", LESS_TWO, 2])
        self.assertTurns(["pow", "x", 3])
        places = [[0.5 + step / 40, 0.5 + (step + 1) / 40] for step in range(60)]
        wave = ["sin", ["mul", 40, ["constant", "pi"], "x"]]
        self.assertEqual(asked(wave, "roots", places), [
            ("root", str(sympy.Rational(step, 40)), "0") for step in range(20, 80)])

    def test_a_wrong_answer_is_never_put_in(self):
        wrong = (sympy.sqrt(3), -ROOT_TWO, sympy.Integer(1), ROOT_TWO + sympy.Rational(1, 10 ** 20),
                 ROOT_TWO + sympy.Rational(1, 10 ** 40), ROOT_TWO + sympy.I * sympy.Rational(1, 10 ** 40),
                 sympy.N(ROOT_TWO, 60), sympy.Symbol("a"))
        right = [("root", "√2", "0")]
        self.assertEqual(self.put_in(LESS_TWO, [ROOT_TWO], []), right)
        self.assertEqual(self.put_in(LESS_TWO, [], [(-ROOT_TWO, 2 * ROOT_TWO)]), right)
        for number in wrong:
            with self.subTest(number):
                self.assertEqual(self.put_in(LESS_TWO, [number], []), [("root", "≈", "0")])
                self.assertEqual(self.put_in(LESS_TWO, [number, ROOT_TWO], []), right)
        for family in ((sympy.Integer(0), sympy.pi), (ROOT_TWO, sympy.Integer(0)), (sympy.Symbol("a"), sympy.pi)):
            self.assertEqual(self.put_in(LESS_TWO, [], [family]), [("root", "≈", "0")])

    def test_a_root_beside_a_turning_point_is_not_put_in_for_it(self):
        # The slope at √2, where the curve is 0, is 10⁻⁴⁰, and the turning
        # point is nearer √2 than its decimal is held to.
        near = ["mul", ["add", "x", ["mul", -1, ["sqrt", 2]]],
                ["add", "x", ["mul", -1, ["sqrt", 2]], ["decimal", 1, 40]]]
        self.assertEqual(self.put_in(near, [ROOT_TWO], [], "turns"), [("minimum", "≈", "?")])

    def put_in(self, structure, numbers, families, kind="turns"):
        """What becomes of the point of a structure near √2 when solve's
        answers are these."""
        kind = "roots" if structure is LESS_TWO else kind
        search = points.Search(named(structure), Name("x"))
        found, _ = search.points([[1.3, 1.5]], (points.SOLVED[kind],))
        real, solved._answers = solved._answers, lambda *_: (numbers, families)
        try:
            solved.put(search, found)
        finally:
            solved._answers = real
        return [("+".join(point.kinds), "√2" if point.across == ROOT_TWO else "≈" if point.reach else "?",
                 "?" if point.height is None else str(point.height)) for point in found]

    def test_each_exact_form_is_a_point_by_values_close_by_it(self):
        cases = [["add", ["mul", first, "x"], ["mul", second, ["pow", "x", power]], ["sqrt", under]]
                 for first in (-3, 2) for second in (1, -5) for power, under in ((2, 2), (2, 5), (3, 2))]
        cases += [["add", [name, ["mul", 2, "x"]], ["div", over, 2]]
                  for name in ("sin", "cos", "tan") for over in (-1, 1)]
        chance = Chance(2081)
        cases += [drawn(chance, chance.randint(1, 3)) for _ in range(60)]
        held = {"roots": 0, "turns": 0}
        for part in cases:
            for kind, order in points.SOLVED.items():
                structure = named(part)
                try:
                    search = points.Search(structure, Name("x"))
                except bounds.Unbounded:
                    continue
                found, _ = search.points(PLACES, (order,))
                decimals = [point for point in found if point.reach]
                solved.put(search, found)
                for point in decimals:
                    if not point.reach:
                        held[kind] += all(self.isOne(structure, point, kind) for kind in point.kinds)
        self.assertGreater(min(held.values()), 12, held)


if __name__ == "__main__":
    unittest.main()
