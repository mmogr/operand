"""A number SymPy takes for 0 from 2 digits of it is not 0, and nothing that
asks whether a number is 0 gives an answer that rests on the mistake."""

import unittest

import bridge
import sympy

from bridge import check, coding, decimals, searches, signs, state
from bridge.tests import patch, probe_zeros, replies
from bridge.tests.test_coding import request

x = sympy.Symbol("x")
# 0.9999999999 and 1.0000000001, which are 1 to 2 digits.
BELOW, ABOVE = '["decimal",9999999999,10]', '["decimal",10000000001,10]'
ACOS, ATANH, ACOSH = '["acos",%s]' % BELOW, '["atanh",%s]' % BELOW, '["acosh",%s]' % ABOVE
ACOS_AS_WRITTEN = '["acos",["div",9999999999,10000000000]]'
below, above = 1 - sympy.Rational(1, 10**10), 1 + sympy.Rational(1, 10**10)
# Bessel's function a little past its first zero, where it is below 0.
PAST = sympy.besselj(0, sympy.Rational(2404825557695773, 10**15))


def exact(structure, checked="no"):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"%s"}'
            % (structure, checked)).encode("utf-8")


class SignsTests(unittest.TestCase):
    def test_sympy_still_takes_these_numbers_for_0_from_2_digits(self):
        # What `held` is there for. If a later SymPy says otherwise here,
        # its own way has changed, and `held` is to be looked at again.
        deep = sympy.acos(1 - sympy.Rational(1, 10**70))
        for number in (sympy.atanh(below), sympy.acosh(above), sympy.acos(below), deep):
            with self.subTest(number):
                self.assertEqual([signs.SYMPYS(number, positive) for positive in (True, False)], [False, False])
        self.assertEqual(sympy.acosh(above).evalf(2), 0)
        self.assertEqual(sympy.atanh(below).evalf(2), sympy.oo)
        # And takes for not below 0 a number that is.
        self.assertIs(signs.SYMPYS(PAST, False), False)
        self.assertLess(sympy.N(PAST, 30), 0)
        # SymPy still asks it by the one function `held` stands in place of.
        self.assertIs(sympy.Expr._eval_is_extended_positive_negative, signs.held)
        asked = []
        with patch.attribute(sympy.Expr, "_eval_is_extended_positive_negative",
                             lambda self, positive: asked.append(positive)):
            self.assertIsNone(sympy.asinh(sympy.Rational(3, 7) + sympy.sqrt(2)).is_positive)
        self.assertIn(True, asked)

    def test_a_number_is_above_0_or_below_it_where_its_decimals_show_it(self):
        deep = 1 - sympy.Rational(1, 10**70)
        for number in (sympy.atanh(below), sympy.acosh(above), sympy.acos(below), sympy.acos(deep), sympy.atanh(deep)):
            with self.subTest(number):
                self.assertIs(number.is_positive, True)
                self.assertIs(number.is_zero, False)
        self.assertIs(sympy.atanh(-below).is_negative, True)
        self.assertIs(signs.held(PAST, False), True)
        self.assertIs(signs.held(PAST, True), False)
        # What SymPy says from 2 digits stands where the decimals show the same.
        for number, sign in ((sympy.asinh(sympy.Rational(3, 7)), 1), (sympy.atanh(sympy.Rational(-3, 7)), -1),
                             (sympy.erf(2) - 1, -1)):
            with self.subTest(number):
                self.assertEqual([signs.held(number, positive) for positive in (True, False)], [sign > 0, sign < 0])
        # A number that is not real is neither.
        apart = sympy.acosh(sympy.Rational(1, 2))
        self.assertEqual(decimals.sign(apart), (0, True))
        self.assertEqual([signs.held(apart, positive) for positive in (True, False)], [None, None])
        # Which of two numbers is the larger goes by the same: SymPy's 2
        # digits of each of these differences say that neither is.
        small = sympy.acosh(above)
        self.assertEqual(signs.N2(small, sympy.S.Zero), 0)
        self.assertEqual([small > 0, small < 0, small >= 0, sympy.sqrt(small) > 0], [True, False, True, True])
        self.assertEqual([sympy.atanh(-below) < 0, PAST < 0, PAST > 0], [True, True, False])
        self.assertGreater(signs.N2(PAST, sympy.S.Zero), 0)
        self.assertEqual(signs.compared(sympy.pi, sympy.Integer(3)), signs.N2(sympy.pi, sympy.Integer(3)))
        with patch.attribute(decimals, "sign", lambda value: self.fail("asked")):
            self.assertEqual(signs.compared(sympy.Rational(1, 3), sympy.Rational(1, 4)), sympy.Rational(1, 12).evalf(2))
            self.assertIsNone(signs.compared(x, sympy.Integer(1)))

    def test_sympys_own_answer_stands_where_the_decimals_show_nothing(self):
        # This number is 0, which expanding does not show: its decimals show
        # nothing of it, and what SymPy says of it stands, whatever that is.
        nothing = sympy.atan(sympy.Rational(1, 2)) + sympy.atan(sympy.Rational(1, 3)) - sympy.pi / 4
        self.assertEqual(decimals.sign(nothing), (None, True))
        # (The decimals are asked first, with SymPy's own way in place: a
        # working that is told that every number is above 0 goes astray.)
        self.assertIsNone(signs.sign(nothing))
        for said in (False, True):
            with patch.attribute(signs, "SYMPYS", lambda self, positive, said=said: said):
                self.assertIs(signs.held(nothing, True), said)
        signs.UNSHOWN.clear()
        # One that is shown to be 0 is neither above it nor below.
        shown = sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1
        self.assertEqual(decimals.sign(shown), (0, True))
        self.assertEqual(signs.sign(shown), 0)
        with patch.attribute(signs, "SYMPYS", lambda self, positive: True):
            self.assertEqual([signs.held(shown, positive) for positive in (True, False)], [False, False])
        # The real part of acosh(3/10) is 0 in every working, and SymPy's 2
        # digits say it is neither above 0 nor below it, which is right: so
        # SymPy still knows that the real part of acosh(3/10) is 0.
        turned = sympy.acosh(sympy.Rational(3, 10))
        self.assertEqual(decimals.sign(sympy.re(turned)), (None, True))
        self.assertEqual([signs.held(sympy.re(turned), positive) for positive in (True, False)], [False, False])
        self.assertIs(sympy.re(turned).is_zero, True)
        self.assertEqual(sympy.sqrt(turned**2), turned)
        # Where SymPy's 2 digits have an imaginary part it takes the number
        # for one that is not real, and goes on by that: 1 − atan 3 written
        # with logarithms is below 0, as its decimals show, and with that
        # said SymPy's series of a power does not end.
        written = 1 - sympy.I * (-sympy.log(1 + 3 * sympy.I) + sympy.log(1 - 3 * sympy.I)) / 2
        self.assertEqual(decimals.sign(written), (-1, True))
        self.assertTrue(written.evalf(2).has(sympy.I))
        with patch.attribute(decimals, "sign", lambda value: self.fail("asked")):
            self.assertEqual([signs.held(written, positive) for positive in (True, False)], [False, False])
            # Where SymPy says nothing, nothing is asked of the decimals.
            with patch.attribute(signs, "SYMPYS", lambda self, positive: None):
                self.assertIsNone(signs.held(sympy.atanh(below), True))
            # What is not a number, a fraction, and what SymPy left undone, are SymPy's.
            self.assertIsNone(signs.held(sympy.atanh(x), True))
            self.assertIs(signs.held(sympy.Rational(-3, 7), False), True)
            signs.held(sympy.Integral(sympy.exp(-x**2), (x, 0, 1)), True)
        # The sign is the one two workings show, and none where a node of
        # the number is not shown: this is ½, and every working makes it −½.
        self.assertEqual(decimals.sign(PAST), (-1, True))
        lost = 10**3300 * sympy.log(1 + sympy.Rational(1, 10**3300)) - sympy.Rational(1, 2)
        self.assertLess(sympy.N(lost, 100), 0)
        self.assertIsNone(decimals.sign(lost)[0])
        # tanh(cosh 600 − sinh 600) is 10⁻²⁶¹: what rounding leaves of the
        # two terms is no number to take the sign of.
        small = sympy.tanh(sympy.cosh(600) - sympy.sinh(600))
        self.assertIsNone(decimals.sign(small)[0])
        self.assertEqual(decimals.sign(sympy.exp(sympy.tanh(5000)) - 2), (1, True))

    def test_what_is_shown_is_kept_and_what_is_not_is_asked_afresh_by_the_next_request(self):
        fresh = sympy.atanh(1 - sympy.Rational(1, 10**12))
        signs.SHOWN.pop(fresh, None)
        asked = []
        with patch.attribute(decimals, "sign", lambda value: asked.append(value) or (1, True)):
            self.assertEqual([signs.held(fresh, True), signs.held(fresh, False), signs.held(fresh, True)],
                             [True, False, True])
        self.assertEqual((asked, signs.SHOWN.pop(fresh)), ([fresh], 1))
        # A number of which nothing was shown is asked once in a request,
        # and again in the next: nothing but what was shown outlives one.
        del asked[:]
        with patch.attribute(decimals, "sign", lambda value: asked.append(value) or (None, True)):
            said = [signs.SYMPYS(fresh, True), signs.SYMPYS(fresh, False)]
            self.assertEqual([signs.held(fresh, True), signs.held(fresh, False)], said)
            self.assertEqual((asked, fresh in signs.SHOWN, fresh in signs.UNSHOWN), ([fresh], False, True))
            searches.allow()
            self.assertEqual((signs.held(fresh, True), asked, len(signs.UNSHOWN)), (said[0], [fresh, fresh], 1))
            # Nor is one kept whose working SymPy failed at.
            signs.UNSHOWN.clear()
            with patch.attribute(decimals, "sign", lambda value: asked.append(value) or (None, False)):
                self.assertEqual((signs.held(fresh, True), fresh in signs.UNSHOWN), (said[0], False))
        signs.UNSHOWN.clear()
        # A sign that is not shown while SymPy's search is refused is found
        # by the next request that may search, and what was kept goes with
        # SymPy's caches where one was refused.
        with patch.attribute(decimals, "sign", lambda value: (None, True) if searches.REFUSED else (1, True)):
            searches.refuse()
            self.assertEqual(signs.held(fresh, True), said[0])
            searches.allow()
            self.assertIs(signs.held(fresh, True), True)
        self.assertEqual(signs.SHOWN.get(fresh), 1)
        searches.allow()
        self.assertEqual(signs.SHOWN.get(fresh), 1)
        with patch.attribute(searches, "MISSED", True):
            searches.allow()
        self.assertEqual((signs.SHOWN, searches.MISSED), ({}, False))

    def test_a_sign_asked_from_inside_its_own_working_or_too_deep_is_sympys_own(self):
        number = sympy.atanh(1 - sympy.Rational(1, 10**13))
        said = [signs.SYMPYS(number, True), signs.SYMPYS(number, False)]
        self.assertEqual(said, [False, False])
        asked = []

        def itself(value):
            # As decimals asks whether a node is real, and SymPy its sign.
            asked.append(value)
            return (1 if signs.held(value, True) is False else None), True
        signs.SHOWN.pop(number, None)
        with patch.attribute(decimals, "sign", itself):
            self.assertIs(signs.held(number, True), True)
        self.assertEqual((asked, signs.ASKED), ([number], []))
        # And a number asked of from inside the working of another, and so
        # on, is asked only DEEPEST deep.
        del asked[:]

        def another(value):
            asked.append(value)
            signs.held(sympy.atanh(1 - sympy.Rational(1, 10 ** (20 + len(asked)))), True)
            return None, True
        signs.SHOWN.pop(number, None)
        signs.UNSHOWN.clear()
        with patch.attribute(decimals, "sign", another):
            self.assertIs(signs.held(number, True), False)
        self.assertEqual((len(asked), signs.ASKED, signs.UNSHOWN), (signs.DEEPEST, [], {number}))
        signs.UNSHOWN.clear()
        # A sign asked while SymPy is told to work nothing out as it builds
        # is SymPy's own, and nothing is kept of it.
        signs.SHOWN.pop(number, None)
        with sympy.evaluate(False), patch.attribute(decimals, "sign", lambda value: self.fail("asked")):
            self.assertEqual([signs.held(number, True), signs.held(number, False)], said)
        self.assertEqual((number in signs.SHOWN, number in signs.UNSHOWN), (False, False))
        self.assertIs(signs.held(number, True), True)
        # Where the stack runs out inside the working, that is not hidden:
        # SymPy was stopped partway, the request ends there, and its state is
        # put back as after any error (bridge.reply). Nothing is kept of it.
        other = sympy.atanh(sympy.Rational(1, 3)) - sympy.Rational(1, 3)

        def out_of_stack(value):
            raise RecursionError
        with patch.attribute(decimals, "_sign", out_of_stack):
            with self.assertRaises(RecursionError):
                signs.held(other, True)
            self.assertEqual((other in signs.SHOWN, other in signs.UNSHOWN, signs.ASKED), (False, False, []))
            restored = []
            with patch.attribute(state, "restore", lambda: restored.append(1)):
                self.assertEqual(replies.reply(request('["abs",["add",["atanh",["div",1,3]],["div",-1,3]]]', "simplify")),
                                 coding.failure("too-large"))
            self.assertEqual(restored, [1])
        self.assertEqual([signs.held(other, True), signs.held(other, False)], [True, False])

    def test_a_kept_sign_is_not_given_where_one_asked_afresh_would_not_be(self):
        # The guards come before what is kept, so no reply turns on what an
        # earlier request kept.
        number = sympy.atanh(1 - sympy.Rational(1, 10**13))
        said = [signs.SYMPYS(number, True), signs.SYMPYS(number, False)]
        self.assertIs(signs.held(number, True), True)
        self.assertEqual(signs.SHOWN[number], 1)
        with sympy.evaluate(False):
            self.assertEqual([signs.held(number, True), signs.held(number, False)], said)
        deep = [sympy.atanh(1 - sympy.Rational(1, 10 ** (30 + place))) for place in range(signs.DEEPEST)]
        with patch.attribute(signs, "ASKED", deep):
            self.assertEqual([signs.held(number, True), signs.held(number, False)], said)
        with patch.attribute(signs, "ASKED", deep[:1]):
            self.assertIs(signs.held(number, True), True)
        # A request whose reply turned on it: the same with the sign of
        # acos(0.9999999999) kept by a request before it and without.
        data = request('["eq",["mul",["pow",["add",%s,-1],["decimal",2,1]],"x"],1]' % ACOS, "solve", '"x"')
        sympy.core.cache.clear_cache()
        signs.SHOWN.clear()
        without = replies.reply(data)
        sympy.core.cache.clear_cache()
        signs.SHOWN.clear()
        self.assertIs(signs.held(sympy.acos(sympy.Rational(9999999999, 10**10)), True), True)
        self.assertEqual(replies.reply(data), without)

    def test_a_number_written_with_i_or_with_a_part_of_another_keeps_sympys_answer(self):
        tiny = sympy.Rational(1, 10**40)
        for number in (sympy.im(sympy.acos(1 + tiny)), sympy.re(sympy.acosh(1 - tiny)),
                       sympy.acosh(1 + tiny) + sympy.I * sympy.acos(1 - tiny),
                       sympy.I * sympy.acos(1 + tiny)):
            with self.subTest(number), patch.attribute(decimals, "sign", lambda value: self.fail("asked")):
                self.assertIsNone(signs.sign(number))
                for positive in (True, False):
                    self.assertIs(signs.held(number, positive), signs.SYMPYS(number, positive))

    def test_a_difference_that_is_0_is_not_worked_out_node_by_node(self):
        # The check that SymPy simplifies a difference to 0 asks its
        # decimals. Of one that is 0 the whole is worked out twice and no
        # node of it; one written past LARGEST is not worked out at all.
        own, count = decimals.worked, []

        def counted(value, digits):
            count.append(digits)
            return own(value, digits)
        one = sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1
        long = sum((sympy.sin(place) ** 2 + sympy.cos(place) ** 2 - 1 for place in range(1, 60)), sympy.S.Zero)
        self.assertGreater(decimals.size_written(long), decimals.LARGEST)
        with patch.attribute(decimals, "worked", counted), \
                patch.attribute(decimals, "_is_shown_zero", lambda value: self.fail("put to the proof")):
            self.assertFalse(decimals.is_shown_not_zero(one))
            self.assertEqual(len(count), 2)
            self.assertFalse(decimals.is_shown_not_zero(long))
            self.assertEqual(len(count), 2)
            # One that is not 0 is shown, and one with a node that is 0 in it.
            self.assertTrue(decimals.is_shown_not_zero(one + sympy.acos(sympy.Rational(9999999999, 10**10))))
        self.assertTrue(decimals.is_shown_not_zero((sympy.sqrt(2) ** 2 - 2 + sympy.acosh(1 + sympy.Rational(1, 10**10))) * 3))
        self.assertTrue(check.simplified_to_zero(one))

    def test_no_answer_is_0_or_none_because_sympy_took_a_number_for_0(self):
        for operation, expression, arguments, reply in (
                ("simplify", ATANH, "", exact('["atanh",["div",9999999999,10000000000]]')),
                ("simplify", ACOSH, "", exact('["acosh",["div",10000000001,10000000000]]')),
                ("integrate", ACOS, '"x"', exact('["mul","x",%s]' % ACOS_AS_WRITTEN, "symbolically")),
                ("solve", '["eq",["mul",%s,"x"],1]' % ACOS, '"x"',
                 exact('["eq","x",["div",1,%s]]' % ACOS_AS_WRITTEN, "symbolically")),
                ("solve", '["eq",["mul",%s,"x"],%s]' % (ATANH, ATANH), '"x"', exact('["eq","x",1]', "symbolically")),
                ("solve", '["eq",["add","x",%s],"x"]' % ACOSH, '"x"', coding.failure("no-solution")),
                ("inverse", '["matrix",[%s,0],[0,1]]' % ACOSH, "",
                 exact('["matrix",[["div",1,["acosh",["div",10000000001,10000000000]]],0],[0,1]]'))):
            with self.subTest(operation=operation, expression=expression):
                self.assertEqual(replies.reply(request(expression, operation, arguments)), reply)

    def test_what_sympy_was_right_of_is_answered_as_it_was(self):
        infinity, i = '["constant","infinity"]', '["constant","i"]'
        turned = '["acosh",["decimal",3,1]]'
        # acosh(0.3) is imaginary: its real part is 0 in every working.
        self.assertEqual(replies.reply(request('["sqrt",["pow",%s,2]]' % turned, "simplify")), exact('["acosh",["div",3,10]]'))
        self.assertEqual(replies.reply(request('["eq",["sqrt","x"],%s]' % turned, "solve", '"x"')),
                         exact('["eq","x",["pow",["acosh",["div",3,10]],2]]', "symbolically"))
        for operation, expression, arguments in (
                ("solve", '["eq",["add",["pow","x",2],["mul",%s,"x"]],1]' % turned, '"x"'),
                ("eigenvalues", '["matrix",[%s,1],[1,0]]' % turned, ""),
                # 1 − atan 3 comes up written with logarithms, as SymPy takes this limit.
                ("simplify", '["abs",["add",["div",%s,["decimal",99,1]],["cos",["decimal",62,1]],["exp",-2]]]' % i, "")):
            with self.subTest(expression):
                self.assertIn(b'"forms"', replies.reply(request(expression, operation, arguments)))
        limit = '["limit",["pow","x",["add",["atan",3],-1]],"x",%s]' % infinity
        deepest, own = [0], decimals.sign

        def counted(value):
            deepest[0] = max(deepest[0], len(signs.ASKED))
            return own(value)
        with patch.attribute(decimals, "sign", counted):
            self.assertEqual(replies.reply(request(limit, "limit")), exact(infinity))
        self.assertLessEqual(deepest[0], signs.DEEPEST)
        # ∫₀¹ dx/(x² − c) does not converge where c is acos(1 − 10⁻⁴⁰), which
        # is above 0 and under 1, and SymPy says so of c = atanh(1 − 10⁻¹³⁵)
        # too, whose sign 280 digits do not show: with no sign said of that
        # one, its antiderivative comes to 0.
        for number in ('["acos",["add",1,["mul",-1,["decimal",1,40]]]]', '["atanh",["add",1,["mul",-1,["decimal",1,135]]]]',
                       '["atanh",["add",1,["mul",-1,["decimal",1,150]]]]', '["atanh",["add",1,["mul",-1,["decimal",1,300]]]]'):
            with self.subTest(number):
                integral = '["integral",["div",1,["add",["pow","x",2],["mul",-1,%s]]],"x",0,1]' % number
                self.assertEqual(replies.reply(request(integral, "simplify")), coding.failure("does-not-converge"))
        # The integral of e^(−cx) to ∞ where c is Bessel's function past its
        # zero, which is below 0, does not converge. SymPy, told that c is
        # below 0, gives ∞ + 1/c for it, and simplifies that to 0.
        past = '["besselj",0,["decimal",2404825557695773,15]]'
        self.assertEqual(sympy.simplify(sympy.oo + 1 / PAST), 0)
        self.assertEqual(replies.reply(request('["integral",["exp",["mul",-1,%s,"x"]],"x",0,%s]' % (past, infinity), "simplify")),
                         coding.failure("does-not-converge"))
        # A sign asked while solve builds the equation as typed, with
        # nothing worked out, is not kept for the request after it.
        other = '["acosh",2]'
        self.assertIn(b'"forms"', replies.reply(request(
            '["eq",["mul",["pow",["add",%s,-1],["decimal",2,1]],"x"],1]' % other, "solve", '"x"')))
        self.assertEqual(replies.reply(request('["eq",["mul",["pow",%s,["decimal",2,1]],"x"],1]' % other, "solve", '"x"')),
                         exact('["eq","x",["div",1,["root",["acosh",2],5]]]', "symbolically"))
        self.assertEqual(replies.reply(request('["abs",["mul",-1,%s]]' % other, "simplify")), exact(other))

    def test_a_check_does_not_pass_by_the_mistake_that_made_the_answer(self):
        number = sympy.acos(below)
        # With SymPy's own way in place it simplifies this number to 0, and
        # the check of 0 as the integral of it is of 0 less the number.
        with patch.attribute(sympy.Expr, "_eval_is_extended_positive_negative", signs.SYMPYS):
            taken = sympy.acosh(1 + sympy.Rational(1, 10**11))
            self.assertEqual(sympy.simplify(taken), 0)
            self.assertFalse(check.simplified_to_zero(taken))
            self.assertFalse(check.simplified_to_zero(-taken * x))
            checks = check.Checks(check.Points(check.SEED))
            self.assertFalse(checks.zero(sympy.Integer(0) - taken))
        self.assertTrue(decimals.is_shown_not_zero(number))
        # What is 0 for any whole number is tried at a whole number, and
        # what is 0 above 0 at a number above 0.
        whole, above_zero = sympy.Symbol("k", integer=True), sympy.Symbol("a", positive=True)
        self.assertTrue(check.simplified_to_zero(sympy.sin(sympy.pi * whole)))
        self.assertNotEqual(sympy.N(sympy.sin(sympy.pi * check.Points(check.SEED).draw()), 15), 0)
        self.assertTrue(check.simplified_to_zero(sympy.sqrt(above_zero**2) - above_zero))
        self.assertEqual(check._of_its_kind(whole, sympy.Rational(-7, 3)), -7)
        self.assertEqual(check._of_its_kind(above_zero, sympy.Rational(-7, 3)), sympy.Rational(7, 3))
        self.assertEqual(check._of_its_kind(sympy.Symbol("b", negative=True), sympy.Integer(0)), -1)
        self.assertEqual(check._of_its_kind(x, sympy.Rational(-7, 3)), sympy.Rational(-7, 3))
        self.assertTrue(check.simplified_to_zero(sympy.sin(x) ** 2 + sympy.cos(x) ** 2 - 1))
        self.assertTrue(check.simplified_to_zero(sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1))
        self.assertFalse(decimals.is_shown_not_zero(sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1))
        self.assertFalse(decimals.is_shown_not_zero(sympy.log(1 + sympy.Rational(1, 10**3300))))

    def test_the_probe_finds_no_wrong_answer_near_the_limits_of_the_inverse_functions(self):
        counts, wrong = probe_zeros.run(steps=(10,), only=PROBED)
        self.assertEqual(wrong, [])
        self.assertGreater(counts.get("right", 0), 9 * len(PROBED) * len(probe_zeros.REQUESTS) * 2 // 10)


# The numbers `make test-bridge` puts through the probe: those of the
# functions SymPy takes for 0, and some it does not.
PROBED = ("acos(1 − s)", "acosh(1 + s)", "atanh(1 − s)", "atanh(s − 1)", "asin(1 − s) − π/2", "ln(1 + s)",
          "tanh(k) − 1", "erf(k) − 1", "Γ(1 + s) − 1", "acosh(1 − s)", "acos(1 + s)", "atanh(1 + s)",
          "atan 3 − 1 + s", "i·acos(1 − s)")


if __name__ == "__main__":
    unittest.main()
