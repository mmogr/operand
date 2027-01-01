"""The heights of a curve: each entry of sample.py's tables against SymPy's
own value at fixed points, what has no value, what cannot be sampled, and
what one point may cost."""

import json
import os
import unittest

import sympy

import bridge
from bridge import build, coding, sample, sentences
from bridge.tests import replies

# For each entry of HEADS and FUNCTIONS, structures of x, which between them
# use the entry in each way it is worked out.
CASES = {
    "add": [["add", "x", 2], ["add", "x", 2, ["mul", 3, "x"]]],
    "mul": [["mul", "x", 3], ["mul", "x", -2, "x"]],
    "div": [["div", 1, "x"], ["div", "x", 7]],
    "pow": [["pow", "x", 2], ["pow", "x", 3], ["pow", "x", -3], ["pow", "x", ["div", 1, 3]],
            ["pow", "x", ["div", 2, 3]], ["pow", "x", ["div", -5, 3]], ["pow", "x", ["div", 3, 2]],
            ["pow", "x", ["decimal", 2, 1]], ["pow", "x", ["add", ["div", 1, 3], ["pow", 3, -1]]],
            ["pow", "x", ["constant", "pi"]], ["pow", 2, "x"], ["pow", ["constant", "e"], "x"], ["pow", "x", 0]],
    "root": [["root", "x", 3], ["root", "x", 4], ["root", "x", ["div", 3, 2]], ["root", "x", -3], ["root", 5, "x"]],
    "sqrt": [["sqrt", "x"]], "abs": [["abs", "x"]], "degrees": [["degrees", "x"]],
    "factorial": [["factorial", "x"]],
}
POINTS = [(-8, 1), (-5, 2), (-2, 1), (-1, 1), (-3, 7), (0, 1), (1, 3), (1, 1), (3, 2), (4, 1), (27, 1), (60, 7)]


def named(value):
    """A structure written here, with its names made `Name`s."""
    def copy(part):
        return [copy(item) for item in part] if isinstance(part, list) else part
    return coding.structure(copy(value))


def put(structure, number):
    """A structure with `number` in place of each name."""
    if isinstance(structure, coding.Name):
        return number
    return [structure[0]] + [put(part, number) for part in structure[1:]] if isinstance(structure, list) \
        and structure[0] not in ("constant", "decimal") else structure


def heights(structure, points, **values):
    return sample.heights(named(structure), "x", values, points)


def asked(structure, points, values=(), variable="x"):
    """The reply to a request as the app writes one."""
    return replies.reply(('{"version":6,"sample":%s,"variable":"%s","values":%s,"points":%s}' % (
        json.dumps(structure, separators=(",", ":")), variable, json.dumps(list(values), separators=(",", ":")),
        json.dumps(points, separators=(",", ":")))).encode("utf-8"))


class SampleTests(unittest.TestCase):
    def assertClose(self, found, expected):
        self.assertIsNotNone(found)
        self.assertLessEqual(abs(found - expected), 4e-14 * max(1.0, abs(expected)))

    def test_every_entry_of_the_tables_agrees_with_sympy_at_fixed_points(self):
        cases = dict(CASES, **{name: [[name, "x"]] for name in sample.FUNCTIONS})
        self.assertEqual(set(cases), set(sample.HEADS) | set(sample.FUNCTIONS))
        compared = 0
        for name, structures in cases.items():
            some = 0
            for structure in map(named, structures):
                for over, under in POINTS:
                    with self.subTest(structure, point="%d/%d" % (over, under)):
                        try:
                            exact = build.build(put(structure, over if under == 1 else ["div", over, under]))
                        except sentences.Failed:
                            # No value there, as 1/x has none at 0.
                            exact = sympy.nan
                        value = sympy.N(exact, 30)
                        found, = sample.heights(structure, "x", {}, [over / under])
                        if value.is_real and value.is_finite:
                            self.assertClose(found, float(value))
                            some += 1
                        else:
                            self.assertIsNone(found)
                        compared += 1
            self.assertGreater(some, 0, name)
        self.assertGreater(compared, 400)

    def test_the_constants_agree_with_sympy(self):
        for name in sample.CONSTANTS:
            self.assertClose(heights(["constant", name], [0.0])[0], float(build.CONSTANTS[name]))

    def test_what_the_tables_leave_out_cannot_be_sampled(self):
        out = {"eq": 2, "define": 2, "tuple": 2, "list": 2, "derivative": 2, "integral": 2, "sum": 4, "product": 4,
               "limit": 3, "limit-left": 3, "limit-right": 3}
        heads = {head: takes[0] for head, takes in coding.HEADS.items() if head not in sample.HEADS}
        self.assertLessEqual(set(out.items()), set(heads.items()))
        left_out = [[head] + ["x"] * count for head, count in heads.items()]
        left_out += [[name, "x"] for name in build.FUNCTIONS if name not in sample.FUNCTIONS]
        left_out += [["constant", name] for name in coding.CONSTANTS if name not in sample.CONSTANTS and name != "i"]
        left_out += [["f", "x"], ["matrix", ["x"]], ["sin", "x", "x"], "y"]
        self.assertIn(["besselj", "x"], left_out)
        self.assertIn(["constant", "whole-number"], left_out)
        for structure in left_out:
            # Alone, and as a part of what could be.
            for whole in (structure, ["add", 1, structure]):
                with self.subTest(whole):
                    self.assertEqual(asked(whole, [1.0]), coding.failure("cannot-be-sampled"))

    def test_no_point_has_a_value_where_a_part_is_not_real(self):
        for structure in (["pow", ["sqrt", "x"], 2], ["mul", ["sqrt", "x"], ["sqrt", "x"]], ["abs", ["sqrt", "x"]],
                          ["mul", 0, ["ln", "x"]], ["pow", ["ln", "x"], 0], ["div", ["sqrt", "x"], ["sqrt", "x"]]):
            with self.subTest(structure):
                left, right = heights(structure, [-4.0, 4.0])
                self.assertIsNone(left)
                self.assertIsNotNone(right)
        # SymPy, asked for the whole, has a value there.
        self.assertEqual(build.build(["pow", ["sqrt", -4], 2]), -4)
        self.assertEqual(heights(["pow", ["constant", "i"], 2], [1.0]), [None])

    def test_a_point_a_part_is_undefined_at_has_no_value(self):
        for structure, point in ((["div", "x", "x"], 0.0), (["mul", 0, ["div", 1, "x"]], 0.0), (["ln", "x"], 0.0),
                                 (["div", 1, ["div", 1, "x"]], 0.0), (["gamma", "x"], -3.0), (["cot", "x"], 0.0),
                                 (["pow", "x", -2], 0.0), (["root", "x", 0], 2.0), (["atanh", "x"], 1.0)):
            with self.subTest(structure):
                self.assertEqual(heights(structure, [point]), [None])
        self.assertEqual(heights(["add", "x", ["div", 1, 0]], [1.0, 2.0]), [None, None])

    def test_what_is_too_large_for_a_double_has_no_value_and_its_reciprocal_is_0(self):
        for structure in (["pow", ["constant", "e"], "x"], ["pow", "x", 200], ["factorial", "x"], ["cosh", "x"],
                          ["mul", ["pow", 10, 300], ["pow", 10, 300], "x"], ["mul", "x", 10 ** 5000],
                          ["pow", "x", 10 ** 5000], ["exp", "x"], ["sinh", "x"], ["gamma", "x"]):
            with self.subTest(structure[0]):
                self.assertEqual(heights(structure, [1e4]), [None])
                self.assertEqual(heights(["div", 1, ["add", 1, structure]], [1e4]), [0.0])
        self.assertEqual(heights(["div", 1, ["pow", "x", 201]], [-1e4]), [0.0])
        # A difference of two such has no value to give.
        self.assertEqual(heights(["add", ["exp", "x"], ["mul", -1, ["exp", "x"]]], [1e4]), [None])
        self.assertEqual(heights(["pow", -1, 10 ** 400 + 1], [0.0]), [-1.0])
        self.assertEqual(heights(["pow", "x", ["decimal", 1, coding.MAXIMUM_PLACES]], [2.0]), [1.0])
        self.assertEqual(heights(["decimal", 7 * 10 ** 900, 900], [2.0]), [7.0])

    def test_a_named_value_is_read_as_the_number_it_is(self):
        self.assertEqual(heights(["root", "x", "n"], [-8.0], n=3.0), [-2.0])
        self.assertEqual(heights(["pow", "x", ["div", 1, "n"]], [-8.0], n=3.0), [-2.0])
        self.assertEqual(heights(["root", "x", "n"], [-8.0], n=2.0), [None])
        # The double nearest 0.2 is not a fifth, which has a real root.
        self.assertEqual(heights(["pow", "x", "n"], [-32.0], n=0.2), [None])
        self.assertEqual(asked(["mul", "a", "x"], [2.0, 0.1], [["a", 0.5]]), b'{"version":6,"heights":[1.0,0.05]}')

    def test_a_request_not_as_the_app_writes_one_is_refused(self):
        good = b'{"version":6,"sample":"x","variable":"x","values":[],"points":[1.0]}'
        self.assertEqual(replies.reply(good), b'{"version":6,"heights":[1.0]}')
        for old, new in ((b"[1.0]", b"[1]"), (b"[1.0]", b"[1e999]"), (b"[1.0]", b"[NaN]"), (b"[1.0]", b"1.0"),
                         (b"[1.0]", b"[null]"), (b'e":"x"', b'e":"x1"'), (b"[]", b'[["x",1.0]]'),
                         (b"[]", b'[["a",1.0],["a",1.0]]'), (b"[]", b'[["a",1]]'), (b"[]", b'["a"]'),
                         (b'"sample":"x"', b'"sample": "x"'), (b'"sample":"x"', b'"sample":1.5'),
                         (b',"values":[]', b""), (b"[1.0]", b"[" + b"1.0," * 2000 + b"1.0]")):
            with self.subTest(new[:40]):
                self.assertNotEqual(good.replace(old, new), good)
                self.assertEqual(replies.reply(good.replace(old, new)), coding.failure("could-not-do-this"))

    def test_a_place_in_the_plane_is_a_value_of_two_names(self):
        def placed(structure, points, rises, values="[]", names=("x", "y")):
            return replies.reply(('{"version":6,"sample":%s,"variable":"%s","values":%s,"points":%s,"upward":"%s",'
                                 '"rises":%s}' % (json.dumps(structure, separators=(",", ":")), names[0], values,
                                                  json.dumps(points), names[1], json.dumps(rises))).encode("utf-8"))
        self.assertEqual(placed(["div", ["mul", "a", "x"], "y"], [1.0, 3.0, 1.0], [4.0, -2.0, 0.0], '[["a",2.0]]'),
                         b'{"version":6,"heights":[0.5,-3.0,null]}')
        # Either name may be the one across, and neither need be there.
        self.assertEqual(placed(["div", "x", "y"], [1.0], [4.0], names=("y", "x")), b'{"version":6,"heights":[4.0]}')
        self.assertEqual(placed("x", [1.0], [4.0]), b'{"version":6,"heights":[1.0]}')
        self.assertEqual(placed(["root", "x", "y"], [-8.0, 8.0], [3.0, -3.0]), b'{"version":6,"heights":[-2.0,0.5]}')
        for wrong in ((["mul", "x", "y"], [1.0, 2.0], [1.0]), ("x", [1.0], [1]), ("x", [1.0], None),
                      ("x", [1.0], [1.0], '[["y",1.0]]'), ("x", [1.0], [1.0], "[]", ("x", "x")),
                      ("x", [1.0], [1.0], "[]", ("x", "y1"))):
            with self.subTest(wrong):
                self.assertEqual(placed(*wrong), coding.failure("could-not-do-this"))

    def test_the_heads_that_take_the_place_agree_with_sympy_at_places_in_the_plane(self):
        for structure in (["pow", "x", "y"], ["root", "x", "y"], ["mul", ["sin", ["mul", "x", "y"]], ["pow", "y", 2]],
                          ["add", ["pow", "x", 2], ["mul", -1, ["pow", "y", 3]]]):
            built = build.build(named(structure))
            for x, y in ((2.0, 3.0), (0.5, -2.0), (4.0, 0.25)):
                with self.subTest(structure, x=x, y=y):
                    found, = sample.heights(named(structure), "x", {}, [(x, y)], "y")
                    names = {name.name: name for name in built.free_symbols}
                    self.assertClose(found, float(sympy.N(built.subs({names["x"]: x, names["y"]: y}), 30)))

    def test_more_work_than_the_bound_is_refused(self):
        wide = ["add"] + ["x"] * 1500
        self.assertEqual(asked(wide, [1.0] * 2000), coding.failure("too-large"))
        self.assertIn(b"heights", asked(wide, [1.0] * 1000))

    def test_a_place_in_the_plane_may_take_a_fifth_of_the_work(self):
        def placed(terms):
            return replies.reply((
                '{"version":6,"sample":["add",%s],"variable":"x","values":[],"points":[%s],"upward":"y","rises":[%s]}'
                % (",".join(['"x"'] * terms), *[",".join(["1.0"] * 2000)] * 2)).encode("utf-8"))
        self.assertIn(b"heights", placed(199))
        self.assertEqual(placed(200), coding.failure("too-large"))

    def test_what_is_nested_as_deep_as_the_form_allows_is_sampled(self):
        deep = "x"
        for _ in range(coding.MAXIMUM_DEPTH - 1):
            deep = ["pow", deep, 1]
        self.assertEqual(asked(deep, [2.0]), b'{"version":6,"heights":[2.0]}')

    def test_a_point_costs_no_more_for_large_numbers(self):
        # Each would take SymPy, or whole numbers, more than minutes.
        for structure in (["factorial", ["pow", 10, 12]], ["pow", 3, ["pow", 10, ["pow", 10, 10]]],
                          ["factorial", ["factorial", ["factorial", 9]]], ["pow", "x", ["pow", 9, ["pow", 9, 9]]]):
            with self.subTest(structure):
                start = os.times().user
                self.assertEqual(heights(structure, [2.0] * 1000), [None] * 1000)
                self.assertLess(os.times().user - start, 1)

    def test_a_reply_of_heights_leaves_sympys_state_unread(self):
        before = bridge.state.STATE
        asked(["sin", "x"], [1.0])
        asked(["f", "x"], [1.0])
        self.assertIs(bridge.state.STATE, before)


if __name__ == "__main__":
    unittest.main()
