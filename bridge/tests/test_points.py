"""The points marked on a curve: what is one, what is none, and that each is
the point it says, held to polynomials whose roots are known and to values of
80 digits."""

import json
import unittest

import sympy

from bridge import bounds, build, coding, points
from bridge.tests import replies
from bridge.coding import Name

from .test_bounds import DIGITS, Chance, NoValue, drawn, value
from .test_sample import named

PLACES = [[-3.1, -1.7], [-1.7, -0.4], [-0.4, 0.6], [0.6, 1.3], [1.3, 2.2], [2.2, 3.3]]
SQUARE = ["pow", "x", 2]
EXP = ["constant", "e"]


def request(structure, places, variable="x"):
    return ('{"version":6,"points":%s,"variable":"%s","places":%s}' % (
        json.dumps(structure, separators=(",", ":")), variable,
        json.dumps(places, separators=(",", ":")))).encode("utf-8")


def asked(structure, places=PLACES):
    """The points of a structure in the places, asked for as the app does,
    again for the places left."""
    found, left = [], list(places)
    while left:
        reply = json.loads(replies.reply(request(structure, left)))
        if "failed" in reply:
            return reply["failed"]
        found, left = found + reply["points"], left[reply["looked"]:]
    return found


def coordinate(result):
    """An exact number as text, or a decimal as one of ten places, marked as
    the app marks it."""
    if result is None:
        return "?"
    form = result["forms"][0]
    number = build.build(coding.structure(json.loads(json.dumps(form["expression"]))))
    return ("≈%.10f" % float(number)) if form["approximate"] else str(number)


def marks(structure, places=PLACES):
    found = asked(structure, places)
    return found if isinstance(found, str) else [
        ("+".join(point["kinds"]), coordinate(point["across"]), coordinate(point["height"])) for point in found]


def root(across, height="0"):
    return "root", across, height


def turn(kind, across, height):
    return kind, across, height


class Held(unittest.TestCase):
    """Holds a point to the values of its structure close by it."""

    def isOne(self, structure, point, kind):
        """Whether it was held to be one, or could not be: the values close by
        are the same to 80 digits, or are none."""
        across = sympy.N(point.across, DIGITS)
        near = lambda power: max(abs(across), sympy.Float(1, DIGITS) / 10) * sympy.Float(10, DIGITS) ** power
        step = near(-29) if kind == "root" else near(-25)
        try:
            before, here, after = (value(structure, across + sign * step) for sign in (-1, 0, 1))
        except NoValue:
            self.assertFalse(point.reach, (structure, kind, point.across))
            return False
        if kind == "root":
            # An odd root of what is 0 but for its last digits is not as near.
            is_one = before * after <= 0 if point.reach else \
                abs(here) < sympy.Float(10) ** -40 or abs(here) * 10 ** 8 < min(abs(before), abs(after))
        elif before == here == after:
            return False
        else:
            is_one = before > here < after if kind == "minimum" else before < here > after
        self.assertTrue(is_one, (structure, kind, point.across, point.reach, before, here, after))
        if point.height is not None and kind != "root":
            # Its 30 digits: the height is as good as level so near the point,
            # but at a corner. One that is exactly 0 is not, worked out here.
            if point.height == 0:
                self.assertLess(abs(here), sympy.Float(10) ** -40, (structure, point.across, here))
                return True
            self.assertLessEqual(abs(sympy.N(point.height, DIGITS) - here), abs(here) * sympy.Float(10, DIGITS) ** -27,
                            (structure, point.across, point.height, here))
        return True


class PointsTests(Held):
    def assertMarks(self, structure, *expected):
        self.assertEqual(marks(structure), list(expected), structure)

    def test_a_pole_a_jump_a_hole_and_a_constant_are_none(self):
        for structure in (
            ["div", 1, "x"], ["div", 1, SQUARE], ["div", ["abs", "x"], "x"], ["div", SQUARE, "x"], 3, 0,
            ["mul", 0, "x"],
            ["div", ["abs", ["sin", "x"]], ["sin", "x"]], ["div", SQUARE, SQUARE], ["pow", EXP, "x"], ["constant", "i"],
            ["mul", ["constant", "i"], "x"], ["add", ["div", 1, "x"], ["div", -1, "x"]],
            ["add", SQUARE, 1, ["mul", -1, SQUARE]],
            ["pow", ["root", "x", 3], -1], ["pow", ["add", "x", 9], -1],
        ):
            self.assertMarks(structure)

    def test_only_the_roots_of_tan_are_marked_and_not_its_poles(self):
        self.assertMarks(["tan", "x"], root("0"), root("≈3.1415926536"))
        self.assertMarks(["div", ["sin", "x"], "x"], root("≈3.1415926536"))

    def test_a_flat_stretch_is_no_list_of_points(self):
        self.assertMarks(["add", ["abs", "x"], ["abs", ["add", "x", -1]]])
        self.assertMarks(["add", ["abs", "x"], ["mul", -1, "x"]])
        self.assertMarks(["add", ["abs", ["add", "x", 1]], ["abs", ["add", "x", -1]], -2])

    def test_a_root_the_curve_touches_is_one_at_a_rational_number(self):
        self.assertMarks(SQUARE, ("root+minimum", "0", "0"))
        self.assertMarks(["pow", "x", 4], ("root+minimum", "0", "0"))
        self.assertMarks(["mul", ["pow", ["add", "x", -1], 2], ["add", "x", 2]],
                         root("-2"), turn("maximum", "-1", "4"), ("root+minimum", "1", "0"))
        self.assertMarks(["pow", ["add", ["mul", 3, "x"], -1], 2], ("root+minimum", "1/3", "0"))
        self.assertMarks(["add", 1, ["mul", -1, ["cos", "x"]]],
                         ("root+minimum", "0", "0"), turn("maximum", "≈3.1415926536", "≈2.0000000000"))

    def test_one_that_is_not_rational_is_a_turning_point_whose_height_is_not_given(self):
        square = ["add", SQUARE, -2]
        self.assertMarks(["pow", square, 2], turn("minimum", "≈-1.4142135624", "?"), turn("maximum", "0", "4"),
                         turn("minimum", "≈1.4142135624", "?"))
        self.assertMarks(["add", 1, ["sin", "x"]], turn("minimum", "≈-1.5707963268", "?"),
                         turn("maximum", "≈1.5707963268", "≈2.0000000000"))

    def test_two_corners_too_near_to_tell_apart_are_not_taken_for_one(self):
        # Between the two the curve is level.
        square = ["add", SQUARE, -2]
        self.assertMarks(["add", ["abs", square], ["abs", ["add", square, ["mul", -1, ["decimal", 1, 60]]]]],
                         turn("maximum", "0", str(4 + sympy.Rational(1, 10 ** 60))))

    def test_a_height_that_is_only_small_is_not_0(self):
        self.assertMarks(["add", ["pow", ["add", "x", -1], 2], ["decimal", 1, 40]],
                         turn("minimum", "1", "1/1" + "0" * 40))
        # Nor one lost in the rounding of the fifty digits worked in.
        self.assertMarks(["add", 1, SQUARE, ["decimal", 1, 60], -1], turn("minimum", "0", "1/1" + "0" * 60))
        found = asked(["add", ["pow", ["add", SQUARE, -2], 2], ["decimal", 1, 20]])
        self.assertEqual([point["kinds"] for point in found], [["minimum"], ["maximum"], ["minimum"]])
        self.assertEqual(found[2]["height"]["forms"][0], {"expression": ["decimal", 10 ** 29, 49], "approximate": True})

    def test_a_point_is_given_the_same_whatever_place_it_is_found_in(self):
        for structure in (["add", SQUARE, -2], ["sin", "x"], ["add", ["pow", "x", 3], ["mul", -3, "x"], 1],
                          ["mul", "x", ["pow", EXP, ["mul", -1, SQUARE]]], ["root", ["add", SQUARE, -2], 3]):
            given = [json.dumps(asked(structure, [[1.38 - low, 1.6 + low], [1.7 + low, 3.2 + low]]))
                     if structure[0] != "mul" else json.dumps(asked(structure, [[0.6 - low, 0.8 + low]]))
                     for low in (0, 0.01, 0.0371, 0.09)]
            self.assertEqual(len(set(given)), 1, given)
            self.assertIn("across", given[0])

    def test_an_inflection_is_a_root_and_no_turning_point(self):
        for structure in (["pow", "x", 3], ["root", "x", 3], ["atan", ["mul", 100_000, "x"]]):
            self.assertMarks(structure, root("0"))

    def test_an_end_of_the_domain_is_a_root_only_where_it_is_shown_to_be_0(self):
        self.assertMarks(["sqrt", "x"], root("0"))
        self.assertMarks(["add", ["sqrt", "x"], "x"], root("0"))
        self.assertMarks(["acos", "x"], root("1"))
        self.assertMarks(["sqrt", ["add", 4, ["mul", -1, SQUARE]]], root("-2"), turn("maximum", "0", "2"), root("2"))
        # That of √(2 − x²) is not rational, and is not marked.
        self.assertMarks(["sqrt", ["add", 2, ["mul", -1, SQUARE]]], turn("maximum", "0", "sqrt(2)"))
        self.assertMarks(["add", ["sqrt", "x"], 1])

    def test_a_corner_is_a_turning_point_only_where_the_curve_turns(self):
        self.assertMarks(["abs", "x"], ("root+minimum", "0", "0"))
        self.assertMarks(["abs", ["add", SQUARE, -2]], turn("minimum", "≈-1.4142135624", "?"), turn("maximum", "0", "2"),
                         turn("minimum", "≈1.4142135624", "?"))
        self.assertMarks(["abs", ["add", ["abs", "x"], -1]], ("root+minimum", "-1", "0"), turn("maximum", "0", "1"),
                         ("root+minimum", "1", "0"))
        for sign in (1, -1):
            self.assertMarks(["add", "x", ["mul", sign, ["div", ["abs", "x"], 2]]], root("0"))

    def test_a_root_at_which_the_curve_is_vertical_is_found(self):
        square = ["add", SQUARE, -2]
        found = marks(["root", square, 3])
        self.assertEqual([found[0], found[2]], [root("≈-1.4142135624"), root("≈1.4142135624")])
        found = marks(["add", "x", ["root", ["root", square, 5], 3], ["mul", -1, ["sqrt", 2]]])
        self.assertIn(root("≈1.4142135624"), found)

    def test_a_cusp_is_a_turning_point(self):
        self.assertMarks(["pow", "x", ["div", 2, 3]], ("root+minimum", "0", "0"))
        self.assertMarks(["add", 1, ["mul", -1, ["pow", ["add", "x", -1], ["div", 2, 3]]]], root("0"),
                         turn("maximum", "1", "1"), root("2"))

    def test_a_point_with_no_exact_form_here_is_a_decimal_of_thirty_digits(self):
        found = asked(["add", "x", ["mul", -1, ["cos", "x"]]])
        self.assertEqual(found, [{
            "kinds": ["root"],
            "across": {"forms": [{"expression": ["decimal", 739085133215160641655312087674, 30], "approximate": True}],
                       "checked": "numerically"},
            "height": {"forms": [{"expression": 0, "approximate": False}], "checked": "symbolically"}}])

    def test_a_height_that_is_exact_is_given_its_decimal_too(self):
        height = asked(["sqrt", ["add", 2, ["mul", -1, SQUARE]]])[0]["height"]
        self.assertEqual([form["approximate"] for form in height["forms"]], [False, True])
        self.assertEqual(height["checked"], "symbolically")

    def test_an_odd_root_of_a_negative_number_is_an_exact_coordinate(self):
        self.assertMarks(["add", "x", ["pow", -8, ["div", -1, 3]]], root("1/2"))

    def test_a_number_too_long_to_work_out_exactly_is_a_decimal_and_costs_nothing(self):
        far = ["pow", ["pow", "x", 999], 999]
        for structure, places, across in (
            (["mul", ["add", ["mul", 100_000, "x"], -99_991], ["add", 1, far]], [[0.6, 1.3]], "≈0.9999100000"),
            (["mul", ["add", ["mul", 3, "x"], -2], ["add", 1, far]], [[0.0, 1.0]], "≈0.6666666667"),
            (["mul", ["add", ["mul", 3, "x"], -1], ["add", 1, ["pow", far, 9]]], [[0.0, 1.0]], "≈0.3333333333"),
        ):
            self.assertEqual(marks(structure, places), [root(across)])
        largest = [0]

        def held(number):
            size = kept(number)
            largest[0] = max(largest[0], size)
            return size
        kept, points._bits = points._bits, held
        try:
            for part in (far, ["root", ["pow", ["add", "x", ["decimal", 1, 200]], 900], 7], ["sqrt", ["pow", "x", 900]],
                         ["pow", ["div", 1, ["add", 1, ["pow", "x", 700]]], -900], ["mul"] + [["pow", "x", 500]] * 40,
                         ["add"] + [["div", 1, ["add", ["pow", "x", 90], number]] for number in range(1, 40)],
                         ["root", "x", ["decimal", 1, 900]], ["pow", 2, ["mul", "x", 10 ** 900]]):
                for order in (0, 1):
                    points._is_zero(named(part), Name("x"), sympy.Rational(99_991, 100_000), order)
        finally:
            points._bits = kept
        self.assertLess(largest[0], 40 * points.MOST_BITS)

    def test_an_expression_with_numbers_too_long_cannot_be_marked(self):
        for number in (10 ** 50_000, ["decimal", 1, 50_000], ["decimal", 10 ** 50_000, 1]):
            with self.assertRaises(bounds.Unbounded):
                points.Search(named(["add", "x", number]), Name("x"))

    def test_a_height_of_too_many_digits_is_not_given(self):
        large = ["pow", 10, 900]
        self.assertMarks(["add", ["mul", large, large], ["cos", "x"]], turn("minimum", "≈3.1415926536", "?"))

    def test_a_number_too_small_for_a_double_is_not_taken_for_0(self):
        # It is −9·cos x, whose turning point at 0 is a minimum.
        one = ["mul", ["decimal", 1, 400], 10 ** 401]
        for point in asked(["mul", ["add", 1, ["mul", -1, one]], ["cos", "x"]], [[-1.0, 1.0]]):
            self.assertEqual(point["kinds"], ["minimum"])

    def test_two_points_closer_than_the_digits_tell_are_not_joined(self):
        third = ["add", "x", ["div", -1, 3]]
        self.assertMarks(["mul", third, ["add", third, ["mul", -1, ["decimal", 1, 40]]]],
                         root("1/3"), turn("minimum", "≈0.3333333333", "?"))

    def test_a_point_on_its_own_at_which_the_value_is_0_is_a_root(self):
        self.assertMarks(["sqrt", ["mul", -1, SQUARE]], root("0"))

    def test_what_cannot_be_marked_says_so(self):
        for structure in (["gamma", "x"], ["erf", "x"], ["factorial", "x"], ["besselj", 0, "x"], ["mul", "a", "x"],
                          ["add"] + [["sin", ["mul", number, "x"]] for number in range(2, 40)]):
            self.assertEqual(asked(structure), "cannot-be-marked", structure)
        self.assertMarks(["add", "x", -1], root("1"))

    def test_a_request_that_is_not_one_is_refused(self):
        for places in ([[1, 2]], [[1.0, 1.0]], [[2.0, 1.0]], [[1.0]], [[0.0, 2.0], [1.0, 3.0]], [1.0], "x",
                       [[float(place), place + 1.0] for place in range(points.MOST_PLACES + 1)]):
            self.assertEqual(json.loads(replies.reply(request("x", places)))["failed"], "could-not-do-this", places)
        for data in (b'{"version":6,"points":"x","variable":"x"}',
                     b'{"version":6,"points":"x","variable":"1","places":[]}',
                     b'{"version":6,"points": "x","variable":"x","places":[]}',
                     b'{"version":6,"points":"x","variable":"x","places":[[0.0,NaN]]}'):
            self.assertEqual(json.loads(replies.reply(data))["failed"], "could-not-do-this", data)

    def test_a_root_so_flat_that_doubles_do_not_tell_it_from_0_about_it_is_one(self):
        for name in ("sin", "tan", "atan"):
            self.assertIn(root("0"), marks(["add", [name, "x"], ["mul", -1, "x"]]), name)
        self.assertIn(root("1"), marks(["add", ["pow", "x", 3], ["mul", -3, SQUARE], ["mul", 3, "x"], -1]))

    def test_a_level_stretch_narrower_than_what_is_looked_at_whole_has_no_point(self):
        def level(first, last, size):
            return ["add", ["abs", ["add", "x", first]], ["abs", ["add", "x", last]], ["mul", -1, size]]
        thousandth, hundredth = ["div", 1, 1000], ["decimal", 1, 2]
        for structure, places in (
            (level(["mul", -1, thousandth], thousandth, ["div", 2, 1000]),
             ([[-0.5, 0.7]], [[-1.0, 1.0]], [[-3.0, 0.1]], [[-20.0, 31.0]])),
            (level(-1, ["mul", -1, ["decimal", 101, 2]], hundredth), ([[-10.0, 10.0]], [[0.5, 1.7]], [[0.0, 9.0]])),
        ):
            for place in places:
                self.assertEqual(marks(structure, place), [], (structure, place))

    def test_a_level_stretch_has_no_point_however_narrow(self):
        def cube(first):
            return ["pow", ["pow", ["add", "x", first], 2], ["div", 3, 2]]
        for digits in (4, 8, 11, 13, 17, 25, 40, 60):
            size = ["decimal", 1, digits]
            for centre in (0, 1, -2):
                near = [["add", "x", -centre, size], ["add", "x", -centre, ["mul", -1, size]]]
                level = ["add", ["abs", near[0]], ["abs", near[1]], ["mul", -2, size]]
                arc = ["mul", ["sqrt", near[0]], ["sqrt", ["mul", -1, near[1]]]]
                for structure in (
                    level, ["add", level, 1], ["pow", level, 2], ["exp", level],
                    # Of |u|³, written another way, and 0 between.
                    ["add", cube(near[1][-1]), ["pow", near[1], 3], cube(size), ["mul", -1, ["pow", near[0], 3]]]
                    if not centre else level,
                    # It is 0 all along, and has a value nowhere else.
                    ["add", ["pow", arc, 2], ["pow", "x", 2], ["mul", -1, ["pow", size, 2]]] if not centre else level,
                ):
                    for places in ([[-3.1, 3.3]], [[centre - 0.4, centre + 0.7]], [[centre - 1e-6, centre + 3e-6]]):
                        self.assertEqual(marks(structure, places), [], (structure, places))

    def test_a_flat_root_is_one_though_a_part_may_have_a_corner_there(self):
        third = ["add", "x", ["div", -1, 3]]
        cube = ["pow", ["add", "x", -1], 3]
        for structure, across in (
            (["pow", ["pow", third, 2], ["div", 3, 2]], "1/3"), (["sqrt", ["abs", ["div", cube, ["add", 2, "x"]]]], "1"),
            (["abs", ["mul", cube, ["add", "x", 4], third]], "1"), (["acos", ["mul", 3, "x"]], "1/3"),
            (["acosh", ["mul", 3, "x"]], "1/3"), (["pow", ["add", "x", ["mul", -1, ["div", 1, 3]]], ["div", 8, 3]], "1/3"),
            (["sqrt", ["mul", -1, ["pow", third, 4]]], "1/3"), (["add", ["abs", ["ln", 1]], ["abs", third]], "1/3"),
        ):
            self.assertIn(across, [point[1] for point in marks(structure) if point[0].startswith("root")], structure)
        self.assertMarks(["pow", "x", ["div", 8, 3]], ("root+minimum", "0", "0"))

    def test_curves_that_touch_0_have_their_roots_in_every_form_and_level_ones_beside_them_none(self):
        # Under each: itself, |u|, √|u|, ∛u, |u|³, |u|(x + 9) and |u| + |2u|.
        # One left out is a root there is that is not proved.
        both, none = ["0", "1"], []
        for name, part, expected in (
            ("x² − 2x + 1", ["add", SQUARE, ["mul", -2, "x"], 1], [["1"], ["1"], none, none, none, ["1"], ["1"]]),
            ("x − sin x", ["add", "x", ["mul", -1, ["sin", "x"]]], [["0"], ["0"], none, ["0"], none, none, none]),
            ("x⁴ − x⁵", ["add", ["pow", "x", 4], ["mul", -1, ["pow", "x", 5]]],
             [both, both, ["0"], both, ["0"], both, both]),
            ("x⁴ − 2x² + 1", ["add", ["pow", "x", 4], ["mul", -2, SQUARE], 1],
             [["-1", "1"], ["-1", "1"], none, ["-1", "1"], none, ["-1", "1"], none]),
            ("x³ − 3x + 2", ["add", ["pow", "x", 3], ["mul", -3, "x"], 2],
             [["-2", "1"], ["-2", "1"], ["-2"], ["-2"], ["-2"], ["-2", "1"], ["-2", "1"]]),
            ("x² − x³", ["add", SQUARE, ["mul", -1, ["pow", "x", 3]]], [both] * 7),
            ("sin x³", ["sin", ["pow", "x", 3]], [["0"]] * 7),
            ("1 − cos x°", ["add", 1, ["mul", -1, ["cos", ["degrees", "x"]]]], [["0"]] * 7),
            ("e^x − 1 − x", ["add", ["pow", EXP, "x"], -1, ["mul", -1, "x"]],
             [["0"], ["0"], none, ["0"], none, ["0"], none]),
        ):
            size = ["abs", part]
            forms = [part, size, ["sqrt", size], ["root", part, 3], ["pow", size, 3], ["mul", size, ["add", "x", 9]],
                     ["add", size, ["abs", ["mul", part, 2]]]]
            for number, (structure, roots) in enumerate(zip(forms, expected)):
                found = {point[1] for point in marks(structure) if "root" in point[0] and "≈" not in point[1]}
                self.assertTrue(set(roots) <= found, (name, number, found))
        # The same parts less a little at each end of a stretch: 0 between.
        for digits in (3, 9, 14, 25, 40):
            for centre in (0, 1):
                ends = [["add", "x", -centre, ["mul", sign, ["decimal", 1, digits]]] for sign in (1, -1)]
                level = ["add", ["abs", ends[0]], ["abs", ends[1]], ["mul", -2, ["decimal", 1, digits]]]
                for structure in (level, ["abs", level], ["pow", level, 3], ["mul", level, ["add", SQUARE, 9]],
                                  ["add", level, ["abs", ["mul", 2, level]]], ["abs", ["sin", level]],
                                  ["sqrt", level], ["root", level, 3]):
                    found = [point for point in marks(structure) if point[1] in ("0", "1") and "root" in point[0]]
                    self.assertEqual(found, [], (structure, digits))

    def shownFirst(self, part, whole=None):
        """Whether a part is shown to be 0 at 0 alone, as far as 1/8."""
        search = points.Search(whole or part, Name("x"))
        span = sympy.Float(0, points.WORKING), sympy.Float(1, points.WORKING) / 8
        try:
            return search._is_first(part, sympy.Integer(0), span, span[1], {})
        except bounds.Undefined:
            return False

    def test_a_part_that_is_not_smooth_at_the_number_is_given_no_derivative(self):
        x = Name("x")
        for part in (["sqrt", x], ["pow", x, ["div", 5, 2]], ["pow", x, ["div", 7, 3]], ["root", x, 3], ["abs", x],
                     ["asin", x], ["acosh", x], ["pow", x, x], ["mul", x, ["abs", x]], ["sin", ["sqrt", x]]):
            self.assertIsNone(points._derivative(part, x), part)
        # x² − x³ is shown so by its second derivative, and with a root or an
        # absolute value in place of x is not, though it is 0 there alone.
        def curve(under):
            return ["add", ["pow", under, 2], ["mul", -1, ["pow", under, 3]]]
        self.assertTrue(self.shownFirst(curve(x)))
        for under in (["sqrt", x], ["abs", x], ["pow", x, ["div", 3, 2]]):
            self.assertFalse(self.shownFirst(curve(under)), under)

    def test_a_derivative_that_is_only_near_0_at_the_number_is_not_0(self):
        # Each has another root nearer than bounds of fifty digits tell.
        x, little = Name("x"), ["decimal", 1, 70]
        for part in (["add", ["pow", x, 2], ["mul", -1, little, x]],
                     ["add", ["pow", x, 3], ["mul", -1, little, x]],
                     ["add", ["pow", x, 4], ["mul", -1, little, ["pow", x, 2]]]):
            self.assertFalse(self.shownFirst(part), part)
        self.assertTrue(self.shownFirst(["add", ["pow", x, 4], ["mul", -1, ["pow", x, 5]]]))

    def test_a_derivative_past_the_most_there_may_be_shows_nothing(self):
        part = ["add", ["pow", Name("x"), 4], ["mul", -1, ["pow", Name("x"), 5]]]
        self.assertTrue(self.shownFirst(part))
        for name, most in (("MOST_ORDER", 3), ("MOST_COST", points._cost(part) + 1)):
            kept = getattr(points, name)
            try:
                search = points.Search(part, Name("x"))
                setattr(points, name, most)
                span = sympy.Float(0, points.WORKING), sympy.Float(1, points.WORKING) / 8
                self.assertFalse(search._is_first(part, sympy.Integer(0), span, span[1], {}), name)
            finally:
                setattr(points, name, kept)

    def test_a_derivative_of_a_structure_is_its_slope(self):
        chance, held = Chance(1717), 0
        for _ in range(400):
            structure = named(drawn(chance, chance.randint(1, 4)))
            slope = points._derivative(structure, Name("x"))
            number = sympy.Rational(chance.randint(-300, 300), 101)
            try:
                expected = bounds.Expression(structure, Name("x"), bounds.Precise(50)).at(sympy.Float(number, 50))[1]
                low, high = bounds.Expression(slope, Name("x"), bounds.Precise(50)).at(sympy.Float(number, 50))[0] \
                    if slope is not None else (None, None)
            except (bounds.Undefined, bounds.Unbounded):
                continue
            if slope is not None:
                self.assertTrue(low <= expected[1] and expected[0] <= high, (structure, slope, number))
                held += points.varies(structure)
        self.assertGreater(held, 60)

    def test_a_root_is_one_though_another_corner_is_very_near(self):
        first = ["add", "x", ["div", -9, 4]]
        for digits in (4, 12, 14, 20, 28):
            second = ["add", first, ["mul", -1, ["decimal", 1, digits]]]
            for places in ([[2.0, 2.6]], [[-3.1, 3.3]], [[-50.0, 51.0]]):
                for structure in (["abs", ["mul", first, second]], ["sqrt", ["abs", ["mul", first, second]]]):
                    found = marks(structure, places)
                    self.assertTrue([point for point in found if "root" in point[0] and point[1] == "9/4"],
                                    (structure, places, found))

    def test_a_point_at_a_corner_is_given_once_whatever_the_place(self):
        chance, corners = Chance(273), 0
        inner = [["add", ["mul", 6, SQUARE], ["mul", 6, "x"], 1], ["add", SQUARE, ["div", -7, 2]],
                 ["add", ["pow", EXP, ["add", "x", ["mul", -1, ["root", 2, 4]]]], ["mul", -1, "x"]],
                 ["mul", ["add", ["pow", "x", 4], ["mul", -12, SQUARE], 3], ["add", SQUARE, ["mul", -1, "x"], -4]],
                 ["add", ["pow", "x", 3], ["mul", -3, "x"], 1], ["add", ["sin", "x"], ["div", -1, 3]]]
        outer = [lambda part: ["abs", part], lambda part: ["sqrt", ["abs", part]], lambda part: ["root", part, 3],
                 lambda part: ["add", ["abs", part], ["div", SQUARE, 100]]]
        for _ in range(80):
            structure = chance.choice(outer)(chance.choice(inner))
            low = chance.uniform(-6, 2)
            ends = [low, low + chance.uniform(0.05, 4), low + chance.uniform(4, 9)]
            places = [ends[:2], ends[1:]]
            for order, kind in enumerate(points.SOLVED):
                found = points.Search(named(structure), Name("x")).points(places, (order,), bounds.INFINITY)[0]
                across = sorted(sympy.N(point.across, 40) for point in found)
                corners += sum(point.zero is not None for point in found)
                for one, other in zip(across, across[1:]):
                    self.assertGreater(other - one, 10 ** -20, (structure, places, kind))
            found = asked(structure, places)
            texts = [json.dumps(point["across"]["forms"][0]) for point in found]
            self.assertEqual(len(set(texts)), len(texts), (structure, places))
        self.assertGreater(corners, 100)

    def test_a_curve_with_a_power_that_is_0_there_turns_at_0(self):
        self.assertMarks(["add", ["pow", EXP, "x"], ["mul", -1, "x"]], turn("minimum", "0", "1"))
        self.assertMarks(["add", ["pow", EXP, "x"], ["mul", -1, "x"], -1], ("root+minimum", "0", "0"))

    def test_a_point_at_the_end_of_a_place_is_in_the_place_it_starts_alone(self):
        for places, count in (([[-1.0, 0.0]], 0), ([[0.0, 1.0]], 1), ([[-1.0, 0.0], [0.0, 1.0]], 1)):
            self.assertEqual(len(asked("x", places)), count, places)

    def test_a_place_with_no_end_of_points_gives_some_and_the_next_place_is_still_looked_in(self):
        reply = json.loads(replies.reply(request(["sin", ["div", 1, "x"]], [[-0.4, 0.6]])))
        self.assertEqual(reply["looked"], 1)
        self.assertGreater(len(reply["points"]), 10)
        found = asked(["sin", ["div", 1, "x"]])
        self.assertTrue(any(coordinate(point["across"]).startswith("≈-") for point in found))

    def test_a_request_stops_after_so_much_work_and_says_how_far_it_came(self):
        structure = ["add"] + [["sin", ["mul", number, "x"]] for number in range(2, 14)]
        reply = json.loads(replies.reply(request(structure, PLACES)))
        self.assertTrue(1 <= reply["looked"] < len(PLACES), reply["looked"])
        for part in (structure, ["sin", ["div", 1, "x"]], ["cos", ["csc", "x"]]):
            search = points.Search(named(part), Name("x"))
            search.points(PLACES)
            # A last point may take a search past its share, by no more than
            # it costs to work out.
            self.assertLess(search.work, points.MOST_WORK + 2 * points.PLACE_WORK
                            + 20 * points.PRECISE_WORK * search.cost, part)

    def test_the_roots_of_polynomials_made_from_them_are_all_found_with_their_kinds(self):
        chance = Chance(208)
        for _ in range(60):
            roots = {}
            for _ in range(chance.randint(1, 3)):
                roots[sympy.Rational(chance.randint(-12, 12), chance.randint(1, 5))] = chance.choice([1, 1, 2, 3])
            sign = chance.choice([1, -1])
            structure = ["mul", sign] + [
                ["pow", ["add", ["mul", int(number.q), "x"], int(-number.p)], power] for number, power in roots.items()]
            places = [[place - 0.125, place + 0.875] for place in map(float, range(-13, 13))]
            found = {point[1]: point[0] for point in marks(structure, places) if point[0].startswith("root")}
            self.assertEqual(set(found), {str(number) for number in roots}, structure)
            for number, power in roots.items():
                self.assertEqual(found[str(number)] == "root", power % 2 == 1, (structure, number))

    def test_every_point_marked_on_expressions_drawn_at_random_is_one(self):
        chance, held = Chance(2080), {"root": 0, "minimum": 0, "maximum": 0}
        for _ in range(500):
            part = drawn(chance, chance.randint(1, 4))
            if chance.random() < 0.4:
                part = ["add", part, chance.choice([-1, 1, -2, ["div", -1, 2]])]
            if chance.random() < 0.3:
                part = [chance.choice(["abs", "sin", "cos"]), part]
            try:
                structure = named(part)
                search = points.Search(structure, Name("x"))
            except bounds.Unbounded:
                continue
            for point in search.points(PLACES)[0]:
                for kind in point.kinds:
                    held[kind] += self.isOne(structure, point, kind)
        self.assertGreater(min(held.values()), 25, held)


if __name__ == "__main__":
    unittest.main()
