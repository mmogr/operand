"""A limit can be asked for from the left or from the right, and is given
only when the values of its body on that side bear it out."""

import unittest

import bridge
import sympy

from bridge import build, coding, samples, sentences, sides, write
from bridge.sentences import Failed
from bridge.tests import patch
from bridge.tests.test_coding import request

INFINITY = '["constant","infinity"]'
MINUS_INFINITY = '["mul",-1,%s]' % INFINITY
x = sympy.Symbol("x")


def limit(side, body, target="0"):
    return bridge.reply(request('["limit-%s",%s,"x",%s]' % (side, body, target), "limit"))


def exact(structure):
    return ('{"version":3,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}' % structure).encode("utf-8")


def over(top, bottom):
    return '["div",%s,%s]' % (top, bottom)


def held_with(template, given):
    """What a limit from one side is held to be when SymPy is made to give
    `given` as its limit."""
    with patch.attribute(sides, "on_side", lambda *_: given):
        return sides.held(template)


class SidesTests(unittest.TestCase):
    def held(self, cases):
        for body, target, left, right in cases:
            for side, expected in (("left", left), ("right", right)):
                with self.subTest(body=body, side=side):
                    reply = coding.failure(expected) if expected in sentences.KEYS else exact(expected)
                    self.assertEqual(limit(side, body, target), reply)

    def test_a_limit_from_one_side_is_the_limit_on_that_side(self):
        e = '["constant","e"]'
        half_pi = over('["constant","pi"]', "2")
        self.held([
            (over("1", '"x"'), "0", MINUS_INFINITY, INFINITY),
            (over('["abs","x"]', '"x"'), "0", "-1", "1"),
            ('["tan","x"]', half_pi, INFINITY, MINUS_INFINITY),
            ('["pow",%s,%s]' % (e, over("1", '"x"')), "0", "0", INFINITY),
            ('["atan",%s]' % over("1", '"x"'), "0", over('["mul",-1,["constant","pi"]]', "2"), half_pi),
            (over("1", '["add","x",-1]'), "1", MINUS_INFINITY, INFINITY),
            # Where the two sides agree, each is the limit from both.
            (over('["sin","x"]', '"x"'), "0", "1", "1"),
            (over("1", '["pow","x",2]'), "0", INFINITY, INFINITY),
            (over('["add",["pow","x",2],-1]', '["add","x",-1]'), "1", "2", "2"),
            ('"x"', "2", "2", "2"),
            # With another name, whatever number the name is.
            (over("1", '["add","x",["mul",-1,"a"]]'), '"a"', MINUS_INFINITY, INFINITY),
            (over('["sin",["mul","a","x"]]', '"x"'), "0", '"a"', '"a"'),
            # Limits a body nears through a part that rounding loses, or
            # while it swings, or after turning within a tenth of the target.
            ('["pow",["cos","x"],%s]' % over("1", '["pow","x",2]'), "0", '["exp",["div",-1,2]]',
             '["exp",["div",-1,2]]'),
            ('["pow",["add",1,["pow","x",2]],%s]' % over("1", '["pow","x",2]'), "0", e, e),
            ('["mul","x",["sin",%s]]' % over("1", '["pow","x",2]'), "0", "0", "0"),
            ('["sin",["mul",30,"x"]]', "0", "0", "0"),
            ('["pow",["add","x",["div",-1,20]],2]', "0", over("1", "400"), over("1", "400")),
            (over("1", '["add","x",["div",-1,20]]'), "0", "-20", "-20"),
            ('["sqrt","x"]', "0", "0", "0"),
        ])

    def test_a_number_the_body_only_moves_towards_is_not_given_as_its_limit(self):
        root_of_square = '["ln",["sqrt",["pow","x",2]]]'
        self.held([
            # SymPy gives −2 from the left, which the body nears by a
            # hundredth of what is left each time; the limit is 0.
            (root_of_square, "-1", "could-not-do-this", "0"),
            ('["ln",["sqrt",["pow",["add","x",-1],2]]]', "0", "could-not-do-this", "0"),
            ('["ln",["pow",["pow","x",2],["div",3,2]]]', "-1", "could-not-do-this", "0"),
            # SymPy gives the limit with the wrong sign.
            ('["abs",["acos","x"]]', "2", "could-not-do-this", "could-not-do-this"),
            ('["abs",["ln","x"]]', "-1", "could-not-do-this", "could-not-do-this"),
            # A limit the body nears too slowly to tell from one it stops
            # short of is refused, though it is right.
            (over("1", '["ln","x"]'), "0", "could-not-do-this", "could-not-do-this"),
            # SymPy gives 2^(1/x) the limit ∞ from the left, where it is 0.
            ('["pow",2,%s]' % over("1", '"x"'), "0", "could-not-do-this", INFINITY),
            ('["pow",["div",1,2],%s]' % over("1", '"x"'), "0", "could-not-do-this", "0"),
        ])
        x_below = sympy.Limit(sympy.log(sympy.sqrt(x**2)), x, -1, dir="-")
        for wrong in (sympy.Integer(-2), sympy.Rational(1, 100), sympy.Rational(1, 10**5)):
            with self.subTest(wrong), self.assertRaises(Failed):
                held_with(x_below, wrong)
        self.assertEqual(held_with(x_below, sympy.Integer(0)), 0)

    def test_with_another_name_a_limit_that_rests_on_its_sign_is_refused_and_never_said_not_to_exist(self):
        root = '["sqrt","a"]'
        self.held([(body, target, "could-not-do-this", "could-not-do-this") for body, target in (
            ('["ln",["mul","a","x"]]', "0"), (over(root, '"x"'), "0"), (over("1", '["sqrt",["mul","a","x"]]'), "0"),
            ('["ln",%s]' % over('"x"', '"a"'), "0"), (over('["ln","a"]', '"x"'), "0"),
            (over("1", '["mul","x",%s]' % root), "0"), ('["pow",["abs","x"],"a"]', "0"),
            (over("1", '["add",["sqrt","x"],["mul",-1,%s]]' % root), '"a"'),
            # −∞ only where cos a is above 0, as it is at most of the numbers a is given.
            ('["ln",["mul","x",["cos","a"]]]', "0"),
            (over('"a"', '"x"'), "0"), ('["pow","x","a"]', "0"),
        )])
        # Each name is given numbers of both signs, below and above 1 in size.
        self.assertEqual(sum(1 for value in sides.VALUES if value > 0), 3)
        self.assertEqual(sum(1 for value in sides.VALUES if value < 0), 3)
        self.assertEqual(sum(1 for value in sides.VALUES if abs(value) > 1), 3)

    def test_a_limit_with_no_value_on_its_side_says_so(self):
        self.held([
            ('["sin",%s]' % over("1", '"x"'), "0", "limit-does-not-exist", "limit-does-not-exist"),
            # ln x is not real below 0, where SymPy gives it the limit −∞.
            ('["ln","x"]', "0", "limit-does-not-exist", MINUS_INFINITY),
            ('["ln",["mul",-1,"x"]]', "0", MINUS_INFINITY, "limit-does-not-exist"),
            (over('["ln","x"]', '"x"'), "0", "limit-does-not-exist", MINUS_INFINITY),
            # −∞·i is no limit to give.
            (over("1", '["sqrt","x"]'), "0", "limit-does-not-exist", INFINITY),
            # An infinity that grows as slowly as ln ln(1/x) is still given.
            ('["ln",["ln",%s]]' % over("1", '"x"'), "0", "limit-does-not-exist", INFINITY),
            # One SymPy hands back undone, and a target that is not real.
            ('["f","x"]', "0", "could-not-do-this", "could-not-do-this"),
            ('"x"', '["constant","i"]', "could-not-do-this", "could-not-do-this"),
            # A body too large to work out so near its target.
            ('["pow",["constant","e"],["pow",["constant","e"],%s]]' % over("1", '"x"'), "0", "1",
             "could-not-do-this"),
        ])

    def test_an_odd_root_is_the_real_root_on_the_side_asked_for(self):
        cube_root, fifth_root = '["root","x",3]', '["root","x",5]'
        self.held([
            # SymPy's principal root of a negative number is not real, and
            # its limit a complex infinity; the body is real on both sides.
            (over("1", cube_root), "0", MINUS_INFINITY, INFINITY),
            ('["pow","x",["div",-1,3]]', "0", MINUS_INFINITY, INFINITY),
            (over("1", '["pow","x",["div",3,5]]'), "0", MINUS_INFINITY, INFINITY),
            (over("1", fifth_root), "0", MINUS_INFINITY, INFINITY),
            ('["pow","x",["div",-2,3]]', "0", INFINITY, INFINITY),
            (over(cube_root, '"x"'), "0", INFINITY, INFINITY),
            (over("1", '["root",["add","x",-2],3]'), "2", MINUS_INFINITY, INFINITY),
            ('["pow",["add","x",["mul",-1,["constant","e"]]],["div",-2,3]]', '["constant","e"]', INFINITY, INFINITY),
            (over("1", '["root",["mul",-1,"x"],3]'), "0", INFINITY, MINUS_INFINITY),
            # A number, at a target the root is negative at.
            (cube_root, "-8", "-2", "-2"), ('["pow","x",["div",2,3]]', "-8", "4", "4"), (cube_root, "0", "0", "0"),
            (over('["sin",%s]' % cube_root, cube_root), "0", "1", "1"),
            # Which way round the root is rests on the sign of a.
            ('["root",["mul","a","x"],3]', "1", "could-not-do-this", "could-not-do-this"),
        ])
        below = sides._real_rooted(1 / x ** sympy.Rational(1, 3), x, sympy.Integer(0), -1, {})
        self.assertEqual(below, -1 / (-x) ** sympy.Rational(1, 3))
        above = sides._real_rooted(1 / x ** sympy.Rational(1, 3), x, sympy.Integer(0), 1, {})
        self.assertEqual(above, 1 / x ** sympy.Rational(1, 3))
        # An even root is left as it is: √x is not real below 0.
        self.assertEqual(sides._real_rooted(sympy.sqrt(x), x, sympy.Integer(0), -1, {}), sympy.sqrt(x))

    def test_at_an_infinity_only_the_side_with_numbers_on_it_is_asked_about(self):
        self.held([
            (over("1", '"x"'), INFINITY, "0", "could-not-do-this"),
            (over("1", '"x"'), MINUS_INFINITY, "could-not-do-this", "0"),
            ('["pow",["add",1,%s],"x"]' % over("1", '"x"'), INFINITY, '["constant","e"]', "could-not-do-this"),
        ])

    def test_a_limit_sympy_gives_from_the_other_side_or_wrongly_is_not_given(self):
        def template(body, side):
            return sympy.Limit(body, x, 0, dir=side)
        for body, side, wrong, key in (
                # The other side's limit, and the other infinity.
                (abs(x) / x, "+", sympy.Integer(-1), "could-not-do-this"),
                (sympy.atan(1 / x), "-", sympy.pi / 2, "could-not-do-this"),
                (1 / x, "+", -sympy.oo, "could-not-do-this"), (1 / x, "-", sympy.oo, "could-not-do-this"),
                # An infinity where the limit is a number, and the reverse.
                (sympy.sin(x) / x, "+", sympy.oo, "could-not-do-this"),
                (1 / x**2, "+", sympy.Integer(7), "could-not-do-this"),
                # Real infinities where the body is not real.
                (sympy.log(x), "-", -sympy.oo, "limit-does-not-exist"),
                (1 / sympy.sqrt(x), "-", sympy.oo, "limit-does-not-exist"),
                (1 / sympy.sqrt(x), "-", -sympy.oo * sympy.I, "limit-does-not-exist"),
                (1 / sympy.sqrt(x), "-", sympy.zoo, "limit-does-not-exist"),
                # An infinity that is not ∞ or −∞ where the body is real: it
                # is not said not to exist on SymPy's word.
                (1 / x, "-", sympy.zoo, "could-not-do-this"), (1 / x, "-", -sympy.oo * sympy.I, "could-not-do-this"),
                (1 / x, "-", sympy.nan, "could-not-do-this"), (sympy.sin(x) / x, "+", sympy.zoo, "could-not-do-this")):
            with self.subTest(body=body, side=side, wrong=wrong):
                with self.assertRaises(Failed) as raised:
                    held_with(template(body, side), wrong)
                self.assertEqual(raised.exception.key, key)
        for body, side, right in ((abs(x) / x, "+", sympy.Integer(1)), (1 / x, "-", -sympy.oo),
                                  (sympy.sqrt(x), "-", sympy.Integer(0)),
                                  (x**sympy.Rational(1, 5), "+", sympy.Integer(0))):
            with self.subTest(body=body, side=side):
                self.assertEqual(held_with(template(body, side), right), right)
                self.assertEqual(sides.held(template(body, side)), right)

        def other_side(self):
            return sympy.Integer(-1)
        with patch.attribute(sympy.Limit, "doit", other_side):
            self.assertEqual(limit("right", over('["abs","x"]', '"x"')), coding.failure("could-not-do-this"))

        def complex_infinity(self):
            return sympy.zoo
        with patch.attribute(sympy.Limit, "doit", complex_infinity):
            self.assertEqual(limit("right", over("1", '"x"')), coding.failure("could-not-do-this"))
            self.assertEqual(limit("left", over("1", '["sqrt","x"]')), coding.failure("limit-does-not-exist"))

    def test_a_limit_held_back_undone_keeps_its_side(self):
        for head, side in (("limit", "+-"), ("limit-left", "-"), ("limit-right", "+")):
            with self.subTest(head):
                structure = coding.structure([head, ["f", "x"], "x", 0])
                built = build.build(structure)
                self.assertEqual(str(built.args[3]), side)
                self.assertEqual(isinstance(built, build.OneSided), head != "limit")
                self.assertEqual(write.write(built), structure)
                # What rebuilds it, as putting a number in place of a name does, keeps what was asked for.
                self.assertEqual(write.write(built.subs(sympy.Symbol("a"), 1)), structure)
        # SymPy holds a limit at an infinity as from the one side it has.
        at_infinity = coding.structure(["limit", ["f", "x"], "x", ["constant", "infinity"]])
        self.assertEqual(write.write(build.build(at_infinity)), at_infinity)
        left = build.build(coding.structure(["limit-left", ["f", "x"], "x", ["constant", "infinity"]]))
        self.assertEqual(write.write(left), at_infinity)

    def test_a_limit_from_both_sides_at_a_target_sympy_holds_a_side_for_is_no_limit_from_a_side(self):
        # At ∞·i SymPy holds the side "-" for a limit from both.
        imaginary = '["mul",%s,["constant","i"]]' % INFINITY
        target = ["mul", ["constant", "infinity"], ["constant", "i"]]
        both = build.build(coding.structure(["limit", ["f", "x"], "x", target]))
        self.assertEqual(str(both.args[3]), "-")
        self.assertNotIsInstance(both, build.OneSided)
        self.assertEqual(write.write(both)[0], "limit")
        asked = request('["limit",%s,"x",%s]' % (over("1", '"x"'), imaginary), "limit")
        self.assertEqual(bridge.reply(asked), exact("0"))
        for side in ("left", "right"):
            self.assertEqual(limit(side, over("1", '"x"'), imaginary), coding.failure("could-not-do-this"))

    def test_a_value_is_worked_out_until_two_workings_agree(self):
        near = {x: sympy.Rational(1, 10**32)}
        lost = (1 + x**2) ** (1 / x**2)
        # To 50 digits 1 + 10⁻⁶⁴ is 1, and the power 1; to more it is e.
        self.assertLess(abs(samples._value(lost, near, 50, sides.MOST) - 1), sympy.Rational(1, 10**40))
        self.assertLess(abs(samples.settled(lost, near, sides.MOST) - sympy.E), sympy.Rational(1, 10**30))
        self.assertLess(abs(samples.settled((1 - sympy.cos(x)) / x**2, near, sides.MOST) - sympy.Rational(1, 2)),
                        sympy.Rational(1, 10**30))
        self.assertEqual(abs(samples.settled(1 / x, near, sides.MOST) - 10**32), 0)
        # Past what is worked out: a power of e as any other.
        self.assertIsNone(samples.settled(sympy.exp(sympy.exp(1 / x)), near, sides.MOST))
        self.assertIsNone(samples.settled(2 ** (1 / x**4), near, sides.MOST))
        self.assertIsNone(samples.settled(1 / x, {x: sympy.Integer(0)}, sides.MOST))

    def test_a_limit_from_both_sides_is_answered_as_it_was(self):
        for body, target, reply in (
                (over('["sin","x"]', '"x"'), "0", exact("1")), (over("1", '["pow","x",2]'), "0", exact(INFINITY)),
                (over("1", '"x"'), "0", coding.failure("limit-does-not-exist")),
                (over('["abs","x"]', '"x"'), "0", coding.failure("limit-does-not-exist")),
                ('["ln","x"]', "0", exact(MINUS_INFINITY))):
            with self.subTest(body):
                self.assertEqual(bridge.reply(request('["limit",%s,"x",%s]' % (body, target), "limit")), reply)

    def test_a_limit_from_one_side_is_worked_out_inside_any_expression(self):
        inside = '["add",1,["limit-right",%s,"x",0]]' % over('["abs","x"]', '"x"')
        self.assertEqual(bridge.reply(request(inside)), exact("2"))
        self.assertEqual(bridge.reply(request('["limit-left","x",1,0]', "limit")), coding.failure("could-not-do-this"))
        self.assertEqual(bridge.reply(request('["limit-left","x","x"]', "limit")), coding.failure("could-not-do-this"))


if __name__ == "__main__":
    unittest.main()
