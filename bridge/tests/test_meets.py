"""Where two curves meet: what is marked and at what height, that both curves
are there, and when they are said to be the same."""

import json
import unittest

import sympy

from bridge import bounds, build, check, meets, points, sentences, solved
from bridge.tests import replies
from bridge.coding import Name

from . import patch
from .test_bounds import DIGITS, Chance, NoValue, drawn, value
from .test_points import EXP, PLACES, SQUARE, coordinate
from .test_sample import named


def request(first, second, places=PLACES, solving=False):
    first, second, places = (json.dumps(part, separators=(",", ":")) for part in (first, second, places))
    return ('{"version":6,"points":%s,"meets":%s,"variable":"x","places":%s%s}' % (
        first, second, places, ',"solved":"roots"' if solving else "")).encode("utf-8")


def meeting(first, second, places=PLACES, solving=False):
    """The points given, each as its place and height, and the places in which
    the two are the same, or the sentence said."""
    found, same, looked = [], [], 0
    while looked < len(places):
        reply = json.loads(replies.reply(request(first, second, places[looked:], solving)))
        if "failed" in reply:
            return reply["failed"]
        assert all(point["kinds"] == ["intersection"] for point in reply["points"])
        found += [(coordinate(point["across"]), coordinate(point["height"])) for point in reply["points"]]
        same += [looked + number for number in reply["same"]]
        looked += reply["looked"]
    return found, same


class MeetsTests(unittest.TestCase):
    def assertMeets(self, first, second, *expected, solving=False):
        for pair in ((first, second), (second, first)):
            self.assertEqual(meeting(*pair, solving=solving), (list(expected), []), pair)

    def test_two_curves_meet_where_they_cross_at_the_height_of_both(self):
        self.assertMeets(SQUARE, "x", ("0", "0"), ("1", "1"))
        self.assertMeets(SQUARE, ["add", "x", 1], ("≈-0.6180339887", "≈0.3819660113"),
                         ("≈1.6180339887", "≈2.6180339887"))
        self.assertMeets(["sin", "x"], ["cos", "x"], ("≈-2.3561944902", "≈-0.7071067812"),
                         ("≈0.7853981634", "≈0.7071067812"))
        self.assertMeets(["abs", "x"], 2, ("-2", "2"), ("2", "2"))
        # A level line's height is exact though the place is not.
        self.assertMeets(SQUARE, 2, ("≈-1.4142135624", "2"), ("≈1.4142135624", "2"))
        self.assertMeets(["cos", "x"], ["div", 1, 7], ("≈-1.4274487579", "1/7"), ("≈1.4274487579", "1/7"))

    def test_the_exact_forms_are_those_of_the_place_and_the_height(self):
        self.assertMeets(SQUARE, 2, ("-sqrt(2)", "2"), ("sqrt(2)", "2"), solving=True)
        self.assertMeets(["sin", "x"], ["cos", "x"], ("-3*pi/4", "-sqrt(2)/2"), ("pi/4", "sqrt(2)/2"), solving=True)
        self.assertMeets(["pow", EXP, "x"], 3, ("log(3)", "3"), solving=True)
        self.assertMeets(["cos", "x"], "x", ("≈0.7390851332", "≈0.7390851332"), solving=True)

    def test_a_height_that_cannot_be_told_from_0_is_left_out_until_it_is_shown_to_be_0(self):
        falls = ["add", 2, ["mul", -1, SQUARE]]
        rises = ["add", SQUARE, -2]
        self.assertMeets(rises, falls, ("≈-1.4142135624", "?"), ("≈1.4142135624", "?"))
        self.assertMeets(rises, falls, ("-sqrt(2)", "0"), ("sqrt(2)", "0"), solving=True)

    def test_curves_that_touch_meet_at_a_rational_number(self):
        self.assertMeets(SQUARE, ["add", ["mul", 2, "x"], -1], ("1", "1"))
        self.assertMeets(["sin", "x"], "x", ("0", "0"))

    def test_curves_that_do_not_meet_have_no_point(self):
        self.assertMeets(SQUARE, -1)
        self.assertMeets(["pow", EXP, "x"], "x")
        # Neither where one has no value, nor where one jumps past the other.
        self.assertMeets(["add", ["div", 1, "x"], "x"], ["div", 1, "x"])
        self.assertMeets(["div", ["abs", "x"], "x"], ["div", "x", 5])
        self.assertMeets(["tan", "x"], ["add", 9, ["tan", "x"]])

    def test_curves_that_are_the_same_along_a_narrow_stretch_meet_at_no_point_of_it(self):
        for digits in (3, 8, 11, 13, 20, 40, 60):
            for centre in (0, 1):
                size = ["decimal", 1, digits]
                first = ["add", ["abs", ["add", "x", -centre, size]], ["abs", ["add", "x", -centre, ["mul", -1, size]]]]
                for places in ([[-3.1, 3.3]], [[centre - 0.4, centre + 0.7]]):
                    self.assertEqual(meeting(first, ["mul", 2, size], places)[0], [], (digits, centre, places))

    def test_two_curves_with_corners_have_no_point_twice(self):
        chance = Chance(208273)
        part = ["add", ["mul", 6, SQUARE], ["mul", 6, "x"], 1]
        for _ in range(40):
            first = chance.choice([["abs", part], ["sqrt", ["abs", part]], ["root", part, 3]])
            second = chance.choice([0, "x", ["abs", "x"], ["div", 1, 7], ["add", 1, ["mul", -1, "x"]]])
            low = chance.uniform(-4, 0)
            ends = [low, low + chance.uniform(0.05, 3), low + chance.uniform(3, 6)]
            search = meets.Meeting(named(first), named(second), Name("x"))
            across = sorted(sympy.N(point.across, 40) for point in search.found([ends[:2], ends[1:]])[0])
            for one, other in zip(across, across[1:]):
                self.assertGreater(other - one, 10 ** -20, (first, second, ends))

    def test_curves_written_alike_are_said_to_be_the_same_at_once(self):
        everywhere = list(range(len(PLACES)))
        for structure in (SQUARE, ["tan", "x"], ["abs", "x"]):
            self.assertEqual(meeting(structure, structure), ([], everywhere))
        # Along a stretch, and there alone.
        places = [[-3.0, -1.0], [-1.0, 0.5], [0.5, 1.5], [1.5, 3.0]]
        self.assertEqual(meeting(["abs", "x"], "x", places), ([], [2, 3]))

    def test_curves_written_otherwise_are_shown_to_be_the_same_when_exact_forms_are_asked_for(self):
        for first, second in (
            (["pow", ["add", "x", 1], 2], ["add", SQUARE, ["mul", 2, "x"], 1]),
            (["add", ["pow", ["sin", "x"], 2], ["pow", ["cos", "x"], 2]], 1),
            (["mul", 2, ["sin", "x"], ["cos", "x"]], ["sin", ["mul", 2, "x"]]),
        ):
            self.assertEqual(meeting(first, second, solving=True), ([], list(range(len(PLACES)))))
        places = [[-3.0, -1.0], [1.0, 3.0]]
        self.assertEqual(meeting(["sqrt", SQUARE], "x", places, solving=True), ([], [1]))
        self.assertEqual(meeting(["sqrt", SQUARE], ["mul", -1, "x"], places, solving=True), ([], [0]))
        self.assertEqual(meeting(["add", ["abs", ["add", "x", -1]], 1], "x", places, solving=True), ([], [1]))

    def test_curves_that_are_only_near_are_not_the_same(self):
        near = ["add", SQUARE, ["pow", 10, -30]]
        self.assertEqual(meeting(SQUARE, near, solving=True), ([], []))
        # Nor are two said to be where one of them has no value.
        self.assertEqual(meeting(["mul", 2, ["ln", "x"]], ["ln", SQUARE], [[-3.0, -1.0]], solving=True), ([], []))
        self.assertEqual(meeting(["mul", 2, ["ln", "x"]], ["ln", SQUARE], [[1.0, 3.0]], solving=True)[0], [])

    def test_curves_that_differ_only_where_an_odd_root_is_of_a_negative_number_are_not_the_same(self):
        # SymPy takes (u^(2/3))^(3/2) for u, and the first sixteenth of each
        # of these places, where u is negative, holds no number that is tried.
        twice = lambda part: ["pow", ["pow", part, ["div", 2, 3]], ["div", 3, 2]]
        half = lambda part: ["sqrt", ["pow", part, ["div", 2, 3]]]
        for first, second, place in (
            (half("x"), ["root", "x", 3], [-1.0, 16.5]),
            (half(["sin", "x"]), ["root", ["sin", "x"], 3], [-1.5707963267948966, 48.69468613064179]),
            (twice("x"), "x", [-2.47e-10, 1e-7]),
            (twice(["add", "x", -1]), ["add", "x", -1], [0.9, 4.6]),
            (["pow", ["pow", "x", ["decimal", 8, 1]], ["div", 1, 4]], ["pow", "x", ["decimal", 2, 1]], [-0.3, 9.0]),
        ):
            for pair in ((first, second), (second, first)):
                self.assertEqual(meeting(*pair, [place], solving=True)[1], [], (pair, place))
        # Each is where that is of one sign, as the app reads it there.
        places = [[-3.0, -1.0], [1.0, 3.0]]
        self.assertEqual(meeting(half("x"), ["root", "x", 3], places, solving=True), ([], [1]))
        self.assertEqual(meeting(half("x"), ["mul", -1, ["root", "x", 3]], places, solving=True), ([], [0]))
        self.assertEqual(meeting(["root", ["pow", "x", 3], 3], "x", places, solving=True), ([], [0, 1]))

    def test_what_sympy_is_given_has_the_apps_value_wherever_that_has_one(self):
        chance, held, x = Chance(1208), 0, sympy.Symbol("x")
        for _ in range(500):
            part, power = drawn(chance, chance.randint(1, 2)), ["div", chance.randint(-5, 5), chance.choice([2, 3, 5])]
            part = chance.choice([["pow", part, power], ["pow", ["pow", part, power], ["div", 1, 2]],
                                  ["root", ["mul", part, "x"], 3], ["ln", ["pow", part, power]]])
            low = chance.uniform(-4, 3)
            span = sympy.Float(low, 50), sympy.Float(low + 10 ** chance.uniform(-2, 1), 50)
            try:
                search = meets.Meeting(named(part), 1, Name("x"))
                given = build.build(search._as_real(solved.signed(named(part), search.variable, span), span))
            except (bounds.Undefined, bounds.Unbounded, IndexError, sentences.Failed):
                # The last where a part drawn has no value, as 0 to a negative power.
                continue
            for number in range(5):
                across = sympy.Rational(span[0] + (span[1] - span[0]) * chance.random())
                try:
                    expected = value(named(part), sympy.Float(across, DIGITS))
                except NoValue:
                    continue
                found = sympy.N(given.subs(x, across), 40)
                if not found.is_number or not found.is_finite:
                    continue
                self.assertLess(abs(found - expected), (abs(expected) + 1) * sympy.Float(10) ** -20, (part, across))
                held += 1
        self.assertGreater(held, 500)
        # A root whose index varies has a value, real, where that is odd: −2
        # for one of −8 at 3.
        search = meets.Meeting(named(["root", "x", "x"]), 1, Name("x"))
        for part in (["root", -8, "x"], ["root", ["mul", -1, "x"], "x"], ["pow", ["add", "x", -3], "x"]):
            with self.assertRaises(bounds.Undefined):
                search._as_real(named(part), (sympy.Float(1, 50), sympy.Float(4, 50)))

    def test_neither_the_numbers_tried_nor_what_sympy_says_is_enough_alone(self):
        def near(digits):
            return ["add", SQUARE, ["pow", 10, -digits]]
        # The numbers do not tell these apart, and SymPy does.
        self.assertEqual(meeting(SQUARE, near(50), solving=True), ([], []))
        # And if SymPy were wrong of them, the numbers would tell these.
        with patch.attribute(check, "simplified_to_zero", lambda _: True):
            self.assertEqual(meeting(SQUARE, near(50), solving=True)[1], list(range(len(PLACES))))
            self.assertEqual(meeting(SQUARE, near(30), solving=True), ([], []))
        # One of them has no value at any number tried.
        self.assertEqual(meeting(["pow", ["sqrt", "x"], 2], "x", [[-3.0, -1.0]], solving=True), ([], []))

    def test_sympy_is_asked_once_of_a_pair_for_each_sign_of_the_variable(self):
        first, second = ["pow", ["add", "x", 1], 2], ["add", SQUARE, ["mul", 2, "x"], 1]
        places = [[number / 4, (number + 1) / 4] for number in range(-8, 8)]
        asked, simplified = [], check.simplified_to_zero
        with patch.attribute(check, "simplified_to_zero", lambda value: asked.append(value) or simplified(value)):
            self.assertEqual(meeting(first, second, places, solving=True), ([], list(range(16))))
        self.assertEqual(len(asked), 2)

    def test_the_first_place_is_looked_in_however_dear_the_pair_is(self):
        def long(start):
            return [["div", ["sin", ["mul", number + start, "x"]], number + 3] for number in range(7)]
        first, second = ["add", ["abs", "x"], *long(0)], ["add", *long(1), "x", "x", "x", "x"]
        cost = meets.Meeting(named(first), named(second), Name("x")).cost
        places = [[(number - 32) / 8, (number - 31) / 8] for number in range(64)]
        self.assertGreater(2 * cost * len(places), points.MOST_WORK)
        for pair in ((first, second), (["abs", first], ["abs", first])):
            reply = json.loads(replies.reply(request(*pair, places)))
            self.assertGreaterEqual(reply["looked"], 1, pair)

    def test_a_part_with_no_bounds_or_too_long_a_pair_cannot_be_marked(self):
        self.assertEqual(meeting(["gamma", "x"], "x"), "cannot-be-marked")
        long = ["add"] + ["x"] * (points.MOST_COST - 3)
        self.assertEqual(meeting(long, long), "cannot-be-marked")

    def test_a_request_that_is_not_one_is_refused(self):
        good = request("x", 1, solving=True)
        self.assertNotIn("failed", json.loads(replies.reply(good)))
        for old, new in ((b'"roots"', b'"turns"'), (b'"meets":1', b'"meets": 1'), (b'"meets":1', b'"meets":["no",1]'),
                         (b'"meets":1,"variable":"x"', b'"variable":"x","meets":1'),
                         (b'"points":"x","meets":1', b'"points":"x","meet":1')):
            self.assertIn(old, good)
            self.assertIn("failed", json.loads(replies.reply(good.replace(old, new))), new)

    def test_the_places_not_looked_in_are_left_for_another_request(self):
        wave = ["sin", ["div", 1, "x"]]
        places = [[number / 64, (number + 1) / 64] for number in range(-16, 16)]
        reply = json.loads(replies.reply(request(wave, ["div", "x", 9], places)))
        self.assertTrue(0 < reply["looked"] < len(places))

    def test_every_meeting_of_curves_drawn_at_random_is_on_both(self):
        chance, held, exact, same = Chance(208), 0, 0, 0
        for _ in range(250):
            first, second = drawn(chance, chance.randint(1, 3)), drawn(chance, chance.randint(0, 2))
            try:
                search = meets.Meeting(named(first), named(second), Name("x"))
            except bounds.Unbounded:
                continue
            found, _, alike = search.found(PLACES)
            same += len(alike)
            for point in found:
                across = sympy.N(point.across, DIGITS)
                reach = max(abs(across), sympy.Float(1, DIGITS) / 10) * sympy.Float(10, DIGITS) ** -29
                exact += not point.reach
                try:
                    sides = [value(search.structure, across + sign * reach) for sign in (-1, 0, 1)]
                    heights = [value(curve, across) for curve in search.curves]
                except NoValue:
                    self.assertFalse(point.reach, (first, second, across))
                    continue
                self.assertTrue(sides[0] * sides[2] <= 0 or abs(sides[1]) < sympy.Float(10) ** -40, (first, second, across))
                if point.height:
                    for height in heights:
                        self.assertLessEqual(abs(sympy.N(point.height, DIGITS) - height),
                                             abs(height) * sympy.Float(10, DIGITS) ** -24, (first, second, across))
                held += 1
        self.assertGreater(held, 60)
        self.assertGreater(exact, 10)


if __name__ == "__main__":
    unittest.main()
