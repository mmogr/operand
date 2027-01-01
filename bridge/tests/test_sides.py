"""A limit can be asked for from the left or from the right, or from both
sides, and is given only when the values of its body on each side asked
about bear it out."""

import unittest

import sympy

from bridge import build, coding, samples, sentences, sides, write
from bridge.sentences import Failed
from bridge.tests import patch, replies
from bridge.tests.test_coding import request

INFINITY = '["constant","infinity"]'
MINUS_INFINITY = '["mul",-1,%s]' % INFINITY
x = sympy.Symbol("x")


def limit(side, body, target="0"):
    return replies.reply(request('["limit-%s",%s,"x",%s]' % (side, body, target), "limit"))


def exact(structure):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}' % structure).encode("utf-8")


def over(top, bottom):
    return '["div",%s,%s]' % (top, bottom)


def held_with(template, given):
    """What a limit from one side is held to be when SymPy is made to give
    `given` as its limit."""
    with patch.attribute(sides, "_limit", lambda *_: given):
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
            # short of is refused, though it is right: the distance from
            # the target is no part of the body to work it out nearer by.
            (over("1", '["ln",["add",["pow","x",2],["mul",-1,"x"]]]'), "1", "could-not-do-this", "could-not-do-this"),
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
            ('["ln",["mul","a","x"]]', INFINITY), ('["ln",["mul","a","x"]]', MINUS_INFINITY),
            ('["ln",["add","x","a"]]', MINUS_INFINITY), ('["pow","a","x"]', INFINITY),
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
            # Which way round the root is rests on the sign of a, and the
            # answer is one form whichever it is: ∛a, where SymPy gives
            # −∛(−a) for a below 0.
            ('["root",["mul","a","x"],3]', "1", '["root","a",3]', '["root","a",3]'),
            (cube_root, '"a"', '["root","a",3]', '["root","a",3]'),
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

    def test_a_power_of_a_number_runs_the_way_its_base_takes_it(self):
        def power(base, exponent='"x"'):
            return '["pow",%s,%s]' % (base, exponent)
        half, pi, e = over("1", "2"), '["constant","pi"]', '["constant","e"]'
        # SymPy gives 2ˣ the limit ∞ towards −∞, and 2^(1/x) the limit ∞ at 0 from the left.
        self.assertEqual(sympy.Limit(2**x, x, -sympy.oo).doit(), sympy.oo)
        self.both([
            (power("2"), MINUS_INFINITY, "0"), (power("3"), MINUS_INFINITY, "0"), (power("10"), MINUS_INFINITY, "0"),
            (power(pi), MINUS_INFINITY, "0"), (power(half), MINUS_INFINITY, INFINITY), (power(half), INFINITY, "0"),
            (power("2"), INFINITY, INFINITY), (power("2", '["mul",-1,"x"]'), INFINITY, "0"),
            # Two bases are ordered by their logarithms.
            (over(power("3"), power("2")), MINUS_INFINITY, "0"),
            (over(power("2"), power("3")), MINUS_INFINITY, INFINITY),
            (over(power("3"), power("2")), INFINITY, INFINITY), (over(power("4"), power("2")), MINUS_INFINITY, "0"),
            ('["add",%s,%s]' % (power("2"), power("3")), MINUS_INFINITY, "0"),
            ('["pow",["add",%s,%s],%s]' % (power("2"), power("3"), over("1", '"x"')), INFINITY, "3"),
            # A power of e is ordered with them: e is above 2 and below 3.
            (over(power(e), power("2")), MINUS_INFINITY, "0"), (over(power(e), power("2")), INFINITY, INFINITY),
            (over(power("3"), power(e)), MINUS_INFINITY, "0"), (over(power("3"), power(e)), INFINITY, INFINITY),
            ('["add",%s,["mul",-1,%s]]' % (power("2"), power(e)), INFINITY, MINUS_INFINITY),
            (over(power("10"), power(e, '["mul",3,"x"]')), INFINITY, "0"),
            # The logarithm is put back in the limit.
            (over('["add",%s,-1]' % power("2"), '"x"'), "0", '["ln",2]'),
            (over('["add",%s,["mul",-1,%s]]' % (power("3"), power("2")), '"x"'), "0",
             '["add",["mul",-1,["ln",2]],["ln",3]]'),
            # 0 from the left and ∞ from the right.
            (power("2", over("1", '"x"')), "0", "limit-does-not-exist"),
            (power("3", over("1", '"x"')), "0", "limit-does-not-exist"),
            (power(half, over("1", '"x"')), "0", "limit-does-not-exist"),
            (over("1", '["add",1,%s]' % power("2", over("1", '"x"'))), "0", "limit-does-not-exist"),
            # SymPy gives ∞, and it is 0: the body's values do not bear ∞ out.
            (power('["add",1,%s]' % over("1", '"x"'), '["pow","x",2]'), MINUS_INFINITY, "could-not-do-this"),
        ])
        self.held([
            (power("2", over("1", '"x"')), "0", "0", INFINITY), (power(half, over("1", '"x"')), "0", INFINITY, "0"),
            (power("10", over("-1", '"x"')), "0", INFINITY, "0"),
            # SymPy gives ∞ from the left, where e^(1/x) goes to 0; from the
            # right the body is too large to work out.
            (power("2", power(e, over("1", '"x"'))), "0", "1", "could-not-do-this"),
        ])
        written, back = sides._of_e(2**x + 3 ** (1 / x) + sympy.E**x + x**2, x)
        (size, whole), = back.items()
        self.assertEqual(whole, sympy.log(2))
        self.assertTrue(size.is_positive)
        self.assertEqual(written, sympy.exp(size * x) + sympy.exp(size * sympy.log(3) / sympy.log(2) / x)
                         + sympy.exp(size * x / sympy.log(2)) + x**2)
        # A power of e with no power of a number beside it is left as it is.
        self.assertEqual(sides._of_e(sympy.exp(x) / x, x), (sympy.exp(x) / x, {}))
        # A power of a name, or to a number, is left as it is.
        a = sympy.Symbol("a")
        self.assertEqual(sides._of_e(a**x + x**2 + 2**a, x), (a**x + x**2 + 2**a, {}))

    def test_a_limit_towards_an_infinity_is_held_to_the_values_of_its_body(self):
        towards = sympy.Limit(1 / x, x, sympy.oo)
        for wrong in (sympy.Integer(1), sympy.oo, -sympy.oo, sympy.zoo):
            with self.subTest(wrong), self.assertRaises(Failed) as raised:
                held_with(towards, wrong)
            self.assertEqual(raised.exception.key, "could-not-do-this")
        self.assertEqual(held_with(towards, sympy.Integer(0)), 0)
        root = '["sqrt",["add",["pow","x",2],"x"]]'
        self.both([
            (over('["add",["mul",3,["pow","x",2]],1]', '["add",["pow","x",2],-5]'), MINUS_INFINITY, "3"),
            (over('["add",["mul",2,"x"],1]', '["add","x",-3]'), INFINITY, "2"),
            ('["pow",["add",1,%s],"x"]' % over("1", '"x"'), MINUS_INFINITY, '["constant","e"]'),
            ('["add",%s,["mul",-1,"x"]]' % root, INFINITY, over("1", "2")),
            (over('["ln","x"]', '"x"'), INFINITY, "0"), ('["atan","x"]', INFINITY, over('["constant","pi"]', "2")),
            ('["atan","x"]', MINUS_INFINITY, over('["mul",-1,["constant","pi"]]', "2")),
            ('["mul","x",["pow",["constant","e"],["mul",-1,"x"]]]', INFINITY, "0"),
            ('["mul","x",["sin",%s]]' % over("1", '"x"'), INFINITY, "1"),
            (over('["pow",["constant","e"],"x"]', '"x"'), INFINITY, INFINITY),
            # As slowly as a logarithm, which is worked out far further out.
            (over("1", '["ln","x"]'), INFINITY, "0"), (over('["ln",["ln","x"]]', '["ln","x"]'), INFINITY, "0"),
            ('["ln",["ln","x"]]', INFINITY, INFINITY),
            (over("1", '["ln",["abs","x"]]'), MINUS_INFINITY, "0"),
            # A body too large to work out at 10³² is worked out at 10¹⁶.
            ('["mul",["ln","x"],["pow",["constant","e"],["pow","x",4]]]', INFINITY, INFINITY),
            ('["mul",["ln","x"],["pow",["constant","e"],["mul",-1,["pow","x",4]]]]', INFINITY, "0"),
            # One too large to work out there too is refused, though the limit is ∞.
            ('["pow",["constant","e"],["pow",["constant","e"],"x"]]', INFINITY, "could-not-do-this"),
            # SymPy gives ∞ to the power a, which is no answer.
            ('["pow","x","a"]', INFINITY, "could-not-do-this"),
            ('["pow","x","a"]', MINUS_INFINITY, "could-not-do-this"),
        ])
        self.assertEqual(sympy.Limit(x ** sympy.Symbol("a"), x, sympy.oo).doit(), sympy.oo ** sympy.Symbol("a"))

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
        self.assertEqual(replies.reply(asked), exact("0"))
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

    def both(self, cases):
        for body, target, expected in cases:
            with self.subTest(body=body, target=target):
                reply = coding.failure(expected) if expected in sentences.KEYS else exact(expected)
                self.assertEqual(replies.reply(request('["limit",%s,"x",%s]' % (body, target), "limit")), reply)

    def test_a_limit_from_both_sides_is_given_when_both_sides_have_it(self):
        e = '["constant","e"]'
        self.both([
            (over('["sin","x"]', '"x"'), "0", "1"), (over("1", '["pow","x",2]'), "0", INFINITY),
            ('["pow",2,["mul",-1,%s]]' % over("1", '["pow","x",2]'), "0", "0"),
            (over('["add",["pow","x",2],-1]', '["add","x",-1]'), "1", "2"),
            ('["pow",["add",1,"x"],%s]' % over("1", '"x"'), "0", e),
            (over('["add",1,["mul",-1,["cos","x"]]]', '["pow","x",2]'), "0", over("1", "2")),
            ('["mul","x",["sin",%s]]' % over("1", '"x"'), "0", "0"), ('"x"', "2", "2"),
            # With another name, whatever number the name is.
            (over('["sin",["mul","a","x"]]', '"x"'), "0", '"a"'),
        ])

    def test_sides_shown_to_differ_say_the_limit_does_not_exist(self):
        self.both([(body, target, "limit-does-not-exist") for body, target in (
            (over("1", '"x"'), "0"), (over('["abs","x"]', '"x"'), "0"),
            ('["pow",["constant","e"],%s]' % over("1", '"x"'), "0"), ('["atan",%s]' % over("1", '"x"'), "0"),
            ('["tan","x"]', over('["constant","pi"]', "2")), ('["gamma","x"]', "0"), ('["gamma","x"]', "-1"),
            # SymPy gives each side only bounds, and the body swings.
            ('["sin",%s]' % over("1", '"x"'), "0"),
            # With another name: −∞ and ∞ at every number it is given.
            (over("1", '["add","x",["mul",-1,"a"]]'), '"a"'), (over('"a"', '"x"'), "0"),
        )])

    def test_a_side_whose_limit_is_not_borne_out_is_not_guessed_at_from_the_other(self):
        settles = '["asin",["atan",%s]]' % over("1", '["mul",2,"x"]')
        self.both([(body, target, "could-not-do-this") for body, target in (
            # It is 0, and SymPy's limit from the left is −2.
            ('["ln",["sqrt",["pow","x",2]]]', "-1"), ('["ln",["sqrt",["pow",["add","x",-1],2]]]', "0"),
            # SymPy gives each with the wrong sign, from both sides.
            ('["abs",["acos","x"]]', "2"), ('["abs",["ln","x"]]', "-1"),
            ('["f","x"]', "0"),
            # SymPy gives only bounds, and the body nears a number on each side.
            (settles, "0"),
        )])
        for side in ("left", "right"):
            self.assertEqual(limit(side, settles), coding.failure("could-not-do-this"))
        # The limit SymPy gives from the right is borne out, and not given
        # for both when the left's is not.
        template = sympy.Limit(sympy.log(sympy.sqrt(x**2)), x, -1)
        self.assertEqual(sides._limit(template.args[0], x, sympy.Integer(-1), 1), 0)
        with self.assertRaises(Failed) as raised:
            sides.both(template)
        self.assertEqual(raised.exception.key, "could-not-do-this")
        given = {-1: sympy.Integer(0), 1: sympy.Integer(0)}
        with patch.attribute(sides, "_limit", lambda body, variable, target, sign: given[sign]):
            self.assertEqual(sides.both(template), 0)

    def test_where_the_body_is_real_on_one_side_alone_the_limit_is_that_sides(self):
        self.both([
            ('["sqrt","x"]', "0", "0"), ('["ln","x"]', "0", MINUS_INFINITY), ('["mul","x",["ln","x"]]', "0", "0"),
            ('["pow","x","x"]', "0", "1"), ('["ln",["mul",-1,"x"]]', "0", MINUS_INFINITY),
            (over("1", '["sqrt","x"]'), "0", INFINITY), (over('["sqrt","x"]', '"x"'), "0", INFINITY),
            ('["ln",["ln",%s]]' % over("1", '"x"'), "0", INFINITY),
            # Real on neither side: the two limits are compared as any are.
            ('["sqrt","x"]', "-4", '["mul",2,["constant","i"]]'),
        ])

    def test_an_odd_root_is_real_on_both_sides_of_a_limit_from_both(self):
        cube_root = '["root","x",3]'
        self.both([
            ('["pow","x",["div",-2,3]]', "0", INFINITY), (over(cube_root, '"x"'), "0", INFINITY),
            (over("1", cube_root), "0", "limit-does-not-exist"),
            (over("1", '["root",["add","x",-2],3]'), "2", "limit-does-not-exist"),
            (cube_root, "-8", "-2"), ('["pow","x",["div",2,3]]', "-8", "4"), (cube_root, "0", "0"),
            # One form at every number the name is given, though SymPy
            # gives −∛(−a) where a is below 0.
            ('["root",["mul","a","x"],3]', "1", '["root","a",3]'), (cube_root, '"a"', '["root","a",3]'),
            ('["root",["add","x","a"],5]', "0", '["root","a",5]'),
        ])
        a = sympy.Symbol("a")
        below, above = {a: sympy.Integer(-8)}, {a: sympy.Integer(8)}
        third = sympy.Rational(1, 3)
        self.assertEqual(sides._one_form([(below, -(-a) ** third), (above, a**third)]), a**third)
        self.assertEqual(sides._one_form([(below, sympy.oo), (above, sympy.oo)]), sympy.oo)
        # Forms that are different numbers at one of them are no one form.
        for other in (-a**third, a**third + 1, sympy.oo, sympy.Integer(3)):
            with self.subTest(other), self.assertRaises(Failed) as raised:
                sides._one_form([(below, -(-a) ** third), (above, other)])
            self.assertEqual(raised.exception.key, "could-not-do-this")

    def test_with_another_name_a_limit_from_both_sides_that_rests_on_its_sign_is_refused(self):
        root = '["sqrt","a"]'
        self.both([(body, target, "could-not-do-this") for body, target in (
            # −∞ from the right for a above 0, and from the left for a below it.
            ('["ln",["mul","a","x"]]', "0"), ('["ln",%s]' % over('"x"', '"a"'), "0"),
            ('["ln",["mul","x",["cos","a"]]]', "0"), (over("1", '["sqrt",["mul","a","x"]]'), "0"),
            # The sides differ for a above 0, and the body is not real for a below it.
            (over(root, '"x"'), "0"), (over("1", '["mul","x",%s]' % root), "0"), (over('["ln","a"]', '"x"'), "0"),
            ('["pow",["abs","x"],"a"]', "0"), ('["pow","x","a"]', "0"),
        )])
        self.both([
            # Which side the body is real on rests on the sign of a, and
            # both sides near 0 whichever it is.
            ('["sqrt",["mul","a","x"]]', "0", "0"), ('["mul","x",["sqrt",["mul","a","x"]]]', "0", "0"),
            # Real on the right alone whatever a is.
            ('["ln",["mul",["pow","a",2],"x"]]', "0", MINUS_INFINITY), ('["mul","a",["sqrt","x"]]', "0", "0"),
        ])
        # Where the side rests on a name, sides that differ are not said to have no limit.
        number = (sides.HAS, True, sympy.Integer(1))
        other = (sides.HAS, False, sympy.Integer(2))
        swings = (sides.BOUNDED, False, sympy.AccumBounds(-1, 1))
        self.assertIs(sides._meet(number, other, {}, False), sides.UNKNOWN)
        self.assertIs(sides._meet(number, swings, {}, False), sides.UNKNOWN)
        self.assertEqual(sides._meet(number, (sides.HAS, False, sympy.Integer(1)), {}, False), 1)
        self.assertEqual(sides._meet(number, other, {}, True), 1)
        self.assertIs(sides._meet(number, (sides.HAS, True, sympy.Integer(2)), {}, True), sides.APART)

    def test_bounds_are_no_limit_only_where_the_body_swings_and_they_are_all_there_is(self):
        pi_over = '["sin",%s]' % over('["constant","pi"]', '"x"')
        small = '["mul",["decimal",1,4],["sin",%s]]' % over("1", '"x"')
        swinging = [
            # Each of 10⁻⁸, 10⁻¹⁶ and 10⁻³² is a whole number of half turns
            # of sin(π/x), which is 0 at all three.
            (pi_over, "0"), ('["cos",%s]' % over('["constant","pi"]', '"x"'), "0"),
            ('["sin",%s]' % over('["mul",2,["constant","pi"]]', '"x"'), "0"),
            # A swing of a ten-thousandth is all the width of its bounds.
            (small, "0"), ('["sin","x"]', INFINITY), ('["cos",["mul",["constant","pi"],"x"]]', MINUS_INFINITY),
        ]
        self.both([(body, target, "limit-does-not-exist") for body, target in swinging])
        self.held([(body, "0", "limit-does-not-exist", "limit-does-not-exist") for body in (pi_over, small)])
        for point in sides._points(sympy.Integer(0), 1):
            self.assertEqual(sympy.sin(sympy.pi / point), 0)
        # ∞·sign(bounds), which SymPy gives a body that outgrows every
        # number, is ∞ where the bounds are all above 0: the body goes to ∞.
        inside = (2 + sympy.sin(1 / x)) / x**2
        self.assertTrue(sympy.Limit(inside, x, 0, dir="+").doit().has(sympy.AccumBounds))
        two = '["add",2,["sin",%s]]' % over("1", '"x"')
        self.both([(body, "0", INFINITY) for body in (
            over(two, '["pow","x",2]'), over('["add",2,["cos",%s]]' % over("1", '"x"'), '["abs","x"]'),
            '["mul",["pow",["constant","e"],%s],%s]' % (over("1", '["pow","x",2]'), two))])
        self.both([('["mul","x",["add",2,["sin","x"]]]', INFINITY, INFINITY),
                   ('["mul","x",["add",2,["sin","x"]]]', MINUS_INFINITY, MINUS_INFINITY),
                   (over(two, '"x"'), "0", "limit-does-not-exist")])
        self.held([(over(two, '["pow","x",2]'), "0", INFINITY, INFINITY),
                   (over(two, '"x"'), "0", MINUS_INFINITY, INFINITY)])
        # Where 0 is inside the bounds the body has no end either way, and
        # no limit once its values are shown to pass 1 and −1 both.
        one = '["sin",%s]' % over("1", '"x"')
        self.both([(over(one, '"x"'), "0", "limit-does-not-exist"),
                   ('["mul","x",["sin","x"]]', INFINITY, "limit-does-not-exist"),
                   ('["tan",%s]' % over('["constant","pi"]', '"x"'), "0", "limit-does-not-exist"),
                   ('["mul",["pow",["constant","e"],"x"],["sin","x"]]', INFINITY, "limit-does-not-exist")])
        positive, across = sympy.AccumBounds(1, 3), sympy.AccumBounds(-1, 1)
        self.assertEqual(sides._signed(sympy.oo * sympy.sign(positive)), sympy.oo)
        self.assertEqual(sides._signed(-sympy.oo * sympy.sign(positive)), -sympy.oo)
        self.assertEqual(sides._signed(sympy.oo * sympy.sign(-positive)), -sympy.oo)
        self.assertEqual(sides._signed(sympy.oo * sympy.sign(across)), sympy.AccumBounds(-sympy.oo, sympy.oo))
        for kept in (sympy.oo * sympy.sign(sympy.AccumBounds(0, 1)), sympy.oo * sympy.I * sympy.sign(across), across,
                     sympy.Integer(2), sympy.oo):
            self.assertEqual(sides._signed(kept), kept)
        # An infinity SymPy gives with bounds through 0 is not said to be no
        # limit of a body that goes to 0, or that keeps one sign.
        for body in (x * sympy.sin(1 / x), 1 / x**2, sympy.sin(1 / x)):
            with self.subTest(body), self.assertRaises(Failed) as raised:
                held_with(sympy.Limit(body, x, 0, dir="+"), sympy.AccumBounds(-sympy.oo, sympy.oo))
            self.assertEqual(raised.exception.key, "could-not-do-this")
        # A function of bounds is as wide as its ends are apart.
        self.both([(body, "0", "limit-does-not-exist") for body in (
            '["mul",%s,["atan",["abs",1]]]' % one, '["pow",2,%s]' % one, '["atan",%s]' % one,
            '["mul",["atan",%s],%s]' % (over("1", '"x"'), one))])
        # A body that settles slowly moves as far from one step to the next
        # as one that swings: SymPy gives sin² + cos² bounds, and each of
        # these has a limit, 1, π/2 and 1, that is not said not to exist.
        ones = '["add",["pow",%s,2],["pow",["cos",%s],2]]' % (one, over("1", '"x"'))
        slow = '["pow",["abs","x"],["div",1,100]]'
        drifts = '["add",%s,%s]' % (ones, slow)
        self.both([(drifts, "0", "could-not-do-this"), (ones, "0", "could-not-do-this"),
                   ('["add",["pow",["sin","x"],2],["pow",["cos","x"],2],["pow","x",["div",-1,100]]]', INFINITY,
                    "could-not-do-this")])
        self.held([(drifts, "0", "could-not-do-this", "could-not-do-this"),
                   ('["mul",["asin",["atan",%s]],["add",1,%s]]' % (over("1", '["mul",2,"x"]'), slow), "0",
                    "could-not-do-this", "could-not-do-this")])
        self.assertEqual(sides._limit(sympy.sin(1 / x) ** 2 + sympy.cos(1 / x) ** 2 + abs(x) ** sympy.Rational(1, 100),
                                      x, sympy.Integer(0), 1), sympy.AccumBounds(0, 2))
        # One that swings as slowly as sin(ln x) is shown to only where no
        # step falls at a turn of it.
        self.held([('["sin",["ln","x"]]', "0", "limit-does-not-exist", "could-not-do-this"),
                   ('["cos",["ln","x"]]', "0", "limit-does-not-exist", "limit-does-not-exist")])
        # Bounds SymPy gives a body that settles are not said to be no limit.
        bounds = sympy.AccumBounds(-1, 1)
        for body, given in ((x * sympy.sin(1 / x), bounds), (sympy.sin(x) / x, bounds), (x + 1, bounds),
                            (x * sympy.sin(1 / x), sympy.atan(bounds)), (x + 1, sympy.pi * bounds)):
            with self.subTest(body), self.assertRaises(Failed) as raised:
                held_with(sympy.Limit(body, x, 0, dir="+"), given)
            self.assertEqual(raised.exception.key, "could-not-do-this")

    def test_a_limit_the_body_nears_slowly_is_worked_out_far_nearer_its_target(self):
        eighth = '["pow","x",["div",1,8]]'
        self.both([
            ('["root","x",7]', "0", "0"), (eighth, "0", "0"), ('["pow","x",["div",1,100]]', "0", "0"),
            (over("1", '["ln","x"]'), "0", "0"), ('["root",["add","x",-2],7]', "2", "0"),
            (over("1", '["ln",["add","x",-1]]'), "1", "0"), ('["cos",%s]' % eighth, "0", "1"),
            # Beside a number the root is too small to show there, and the
            # limit, which is 1, is refused.
            ('["add",1,["root",["add","x",-2],9]]', "2", "could-not-do-this"),
        ])
        self.held([('["root","x",7]', "0", "0", "0"), (eighth, "0", "0", "0"),
                   (over("1", '["ln","x"]'), "0", "0", "0")])
        # The nearer points do not stand in for the others: a limit the
        # body is no nearer at each of those is not given.
        near = sympy.Limit(x ** sympy.Rational(1, 8), x, 0, dir="+")
        for wrong in (sympy.Integer(1), sympy.Rational(1, 100), sympy.oo):
            with self.subTest(wrong), self.assertRaises(Failed):
                held_with(near, wrong)
        constant = [sympy.Integer(1)] * 3
        self.assertFalse(sides._nears(constant, sympy.Integer(0), False))
        self.assertFalse(sides._nears(None, sympy.Integer(0), True))
        self.assertTrue(sides._nears([sympy.Rational(1, 2), sympy.Rational(1, 4), sympy.Rational(1, 8)],
                                     sympy.Integer(0), False))
        # So near, a term too small to show in a sum is no value.
        tiny = {x: sympy.exp(-10**8)}
        self.assertIsNone(samples.settled((1 + x) ** (1 / x), tiny, sides.MOST, True))
        self.assertIsNone(samples.settled(1 - sympy.cos(x), tiny, sides.MOST, True))
        self.assertIsNotNone(samples.settled(x ** sympy.Rational(1, 8), tiny, sides.MOST, True))
        self.assertIsNone(sides._nearer(sympy.sqrt(x), x, sympy.Integer(4), 1))
        self.assertIsNotNone(sides._nearer((x - 2) ** sympy.Rational(1, 7), x, sympy.Integer(2), 1))

    def test_a_limit_that_is_right_is_refused_where_its_body_does_not_show_it(self):
        one = '["sin",%s]' % over("1", '"x"')
        logs = '["ln",["ln",["ln",%s]]]' % over("1", '["abs","x"]')
        self.both([(body, target, "could-not-do-this") for body, target in (
            # 0, more slowly than a power, and too large inside the sine to work out nearer.
            (over(one, '["ln","x"]'), "0"), (over('["sin","x"]', '["ln","x"]'), INFINITY),
            # ∞, as slowly as four logarithms.
            ('["ln",%s]' % logs, "0"),
            # The target is not real for a below 0.
            ('["pow","x",2]', '["sqrt","a"]'),
            # 1, after turning 10¹² times within 10⁻⁸ of the target.
            ('["cos",["mul",100000000000000000000,"x"]]', "0"),
            # No limit: it swings too slowly to show, or cannot be worked
            # out, or SymPy gives it no bounds.
            ('["sin",%s]' % logs, "0"), ('["sin",["pow",["constant","e"],%s]]' % over("1", '"x"'), "0"),
            ('["pow",-1,"x"]', INFINITY),
        )])
        self.both([(logs, "0", INFINITY)])

    def test_the_gamma_function_is_worked_out_to_few_enough_digits_to_be_quick(self):
        near = {x: -1 - sympy.Rational(1, 10**32)}
        self.assertIsNotNone(samples.settled(sympy.gamma(x), near, sides.MOST))
        for function in (sympy.gamma(x), sympy.factorial(x)):
            self.assertIsNone(samples._value(function, near, samples.SLOW_DIGITS + 1, sides.MOST))
            self.assertIsNotNone(samples._value(function, near, samples.SLOW_DIGITS, sides.MOST))
        self.assertLess(samples.SLOW_DIGITS, 1000)
        self.held([('["gamma","x"]', "-1", INFINITY, MINUS_INFINITY),
                   ('["gamma","x"]', "-2", MINUS_INFINITY, INFINITY)])

    def test_a_limit_off_the_real_line_is_given_as_sympy_gives_it(self):
        self.assertFalse(any(sides.applies(target) for target in (
            sympy.oo, -sympy.oo, sympy.oo * sympy.I, sympy.I, 1 + sympy.I, sympy.Symbol("a") + sympy.I)))
        self.assertTrue(all(sides.applies(target) for target in (
            sympy.Integer(0), sympy.pi / 2, -sympy.E, sympy.Symbol("a"), sympy.Symbol("a") + 1)))
        imaginary = '["mul",%s,["constant","i"]]' % INFINITY
        self.both([(over("1", '"x"'), imaginary, "0"), ('"x"', '["constant","i"]', '["constant","i"]')])

    def test_a_limit_towards_an_infinity_says_what_its_body_does_there(self):
        self.both([
            ('["pow",["add",1,%s],"x"]' % over("1", '"x"'), INFINITY, '["constant","e"]'),
            ('["sin","x"]', INFINITY, "limit-does-not-exist"), ('["pow",["constant","e"],"x"]', MINUS_INFINITY, "0"),
            ('["ln","x"]', INFINITY, INFINITY), ('["pow","x",2]', MINUS_INFINITY, INFINITY),
            ('["pow",["constant","e"],"x"]', INFINITY, INFINITY),
            # An infinity where the body is not real on the way: ln x towards −∞.
            ('["ln","x"]', MINUS_INFINITY, "limit-does-not-exist"),
            ('["sqrt","x"]', MINUS_INFINITY, "limit-does-not-exist"),
            # An odd root is real on the way to −∞.
            ('["root","x",3]', MINUS_INFINITY, MINUS_INFINITY), ('["root","x",3]', INFINITY, INFINITY),
            (over("1", '["root","x",3]'), MINUS_INFINITY, "0"),
            # With another name the limit must be borne out at every number
            # it is given: ln(a·x) is not real towards ∞ for a below 0.
            ('["ln",["mul","a","x"]]', INFINITY, "could-not-do-this"),
            ('["ln",["mul","a","x"]]', MINUS_INFINITY, "could-not-do-this"),
            ('["ln",["add","x","a"]]', MINUS_INFINITY, "could-not-do-this"),
            ('["ln",["add","x","a"]]', INFINITY, INFINITY), (over('"a"', '"x"'), INFINITY, "0"),
            ('["add",["atan","x"],"a"]', INFINITY, '["add","a",["div",["constant","pi"],2]]'),
        ])

    def test_a_limit_from_one_side_is_worked_out_inside_any_expression(self):
        inside = '["add",1,["limit-right",%s,"x",0]]' % over('["abs","x"]', '"x"')
        self.assertEqual(replies.reply(request(inside)), exact("2"))
        self.assertEqual(replies.reply(request('["limit-left","x",1,0]', "limit")), coding.failure("could-not-do-this"))
        self.assertEqual(replies.reply(request('["limit-left","x","x"]', "limit")), coding.failure("could-not-do-this"))


if __name__ == "__main__":
    unittest.main()
