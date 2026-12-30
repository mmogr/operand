"""An expression that holds a part with no value has none, whatever holds
the part: SymPy takes 6/0 for an infinity it can work with, and 1 over that
for 0. ∞ that is typed, and the ∞ a limit comes to, are still worked with."""

import unittest

import bridge
import sympy

from bridge import build, check, coding, state, templates
from bridge.sentences import Failed
from bridge.tests import patch
from bridge.tests.test_coding import request

INFINITY = '["constant","infinity"]'
MINUS_INFINITY = '["mul",-1,%s]' % INFINITY
HALF_PI = '["div",["constant","pi"],2]'
# 1/(√7 + 6/0), which SymPy makes 0.
OVER_NOTHING = '["div",1,["add",["sqrt",7],["div",6,0]]]'
NO_VALUE, NOT_FINITE = coding.failure("not-defined"), coding.failure("not-finite")


def asked(operation, expression, arguments=""):
    return bridge.reply(request(expression, operation, arguments))


def exact(structure, checked="no"):
    return ('{"version":5,"forms":[{"expression":%s,"approximate":false}],"checked":"%s"}'
            % (structure, checked)).encode("utf-8")


class NoValueTests(unittest.TestCase):
    def test_sympy_still_takes_up_a_part_with_no_value(self):
        # What the rule is there for.
        nothing = sympy.Integer(6) / 0
        self.assertIs(nothing, sympy.zoo)
        self.assertEqual(1 / (sympy.sqrt(7) + nothing), 0)
        self.assertEqual(sympy.atanh(1), sympy.oo)
        self.assertEqual(sympy.atanh(sympy.atanh(1)), -sympy.I * sympy.pi / 2)
        self.assertEqual((1 / sympy.tan(sympy.Symbol("x"))).subs(sympy.Symbol("x"), sympy.pi / 2), 0)

    def test_what_holds_a_part_with_no_value_has_none(self):
        gamma = '["div",["decimal",-112,2],["gamma",-5]]'
        for expression in (
                # Each was 0, and the last but two −1, 1 and 0.
                OVER_NOTHING, '["div",1,["div",1,0]]', '["div",1,["ln",0]]', '["div",1,["tan",%s]]' % HALF_PI,
                '["div",1,["factorial",-1]]', '["abs",["div",9,["gamma",-1]]]',
                '["div",["tanh",["pow",10,-30]],["ln",["mul",0,["decimal",11694,3]]]]',
                '["add",["sinh",%s],["mul",-1,["sec",%s]]]' % (gamma, gamma), '["pow",["div",1,0],0]',
                '["mul","x",["div",1,["div",1,0]]]',
                # And these said so before.
                '["div",1,0]', '["ln",0]', '["tan",%s]' % HALF_PI, '["gamma",0]', '["mul",0,["div",1,0]]',
                '["pow",2,["mul",-1,["div",1,0]]]', '["div",["sin",0],0]'):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), NO_VALUE)
        # For every operation, for a result's other forms and in a matrix.
        for operation, arguments in (("approximate", "10"), ("expand", ""), ("factor", ""), ("differentiate", '"x"'),
                                     ("integrate", '"x"'), ("series", '"x",3'), ("substitute", '"x",2')):
            with self.subTest(operation):
                self.assertEqual(asked(operation, OVER_NOTHING, arguments), NO_VALUE)
        # x + 1/(1/0) = 1 was solved by x = 1.
        self.assertEqual(asked("solve", '["eq",["add","x",["div",1,["div",1,0]]],1]', '"x"'), NO_VALUE)
        self.assertEqual(asked("solve", '["eq",["add","x",["div",1,0]],["add","x",["div",1,0]]]', '"x"'), NO_VALUE)
        self.assertEqual(bridge.reply(('{"version":5,"forms":%s}' % OVER_NOTHING).encode("utf-8")), NO_VALUE)
        self.assertEqual(asked("simplify", '["matrix",[1,["div",1,["div",1,0]]],[0,1]]'), NO_VALUE)
        self.assertEqual(asked("determinant", '["matrix",[1,["div",1,["div",1,0]]],[0,1]]'), NO_VALUE)

    def test_an_infinity_that_comes_of_finite_parts_is_no_value(self):
        # atanh 1 was ∞, and these 0, 0, 1 and −πi/2.
        for expression in ('["atanh",1]', '["div",1,["atanh",1]]', '["exp",["mul",-1,["atanh",1]]]',
                           '["tanh",["atanh",1]]', '["atanh",["atanh",1]]', '["add",["atanh",-1],"x"]'):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), NOT_FINITE)
        self.assertEqual(asked("approximate", '["div",1,["atanh",1]]', "10"), NOT_FINITE)
        with self.assertRaises(Failed) as raised:
            build.build(coding.structure(["atanh", 1]))
        self.assertEqual(raised.exception.key, "not-finite")

    def test_substitute_says_what_the_expression_typed_with_the_replacement_says(self):
        # Each was 0.
        self.assertEqual(asked("substitute", '["div",1,["tan","x"]]', '"x",%s' % HALF_PI), NO_VALUE)
        self.assertEqual(asked("substitute", '["div",1,["div",1,"x"]]', '"x",0'), NO_VALUE)
        self.assertEqual(asked("substitute", '["mul","y",["div",1,["atanh","x"]]]', '"x",1'), NOT_FINITE)
        self.assertEqual(asked("substitute", '["div",1,"x"]', '"x",0'), NO_VALUE)
        self.assertEqual(asked("substitute", '["div",1,["tan","x"]]', '"x",1'), exact('["div",1,["tan",1]]'))
        self.assertEqual(asked("substitute", '["matrix",[1,["div",1,["div",1,"x"]]]]', '"x",0'), NO_VALUE)
        # A replacement with the variable of a sum, an integral, a product
        # or a limit it goes into is not written into that: typed so, the
        # sum of 1/(y − k) over k with k for y would be of 1/(k − k).
        for expression, arguments, found in (
                ('["sum",["div",1,["add","y",["mul",-1,"k"]]],"k",1,3]', '"y","k"',
                 '["add",["div",1,["add","k",-1]],["div",1,["add","k",-2]],["div",1,["add","k",-3]]]'),
                ('["integral",["div",1,["add","y",["mul",-1,"t"],2]],"t",0,1]', '"y",["add","t",-2]',
                 '["add",["ln",["mul",-1,"t"]],["mul",-1,["ln",["add",1,["mul",-1,"t"]]]]]'),
                ('["product",["add","y","k"],"k",1,2]', '"y",["mul",-1,"k"]',
                 '["mul",["add",1,["mul",-1,"k"]],["add",2,["mul",-1,"k"]]]'),
                ('["limit",["div",1,["add","y",["mul",-1,"x"]]],"x",0]', '"y","x"', '["div",1,"x"]'),
                # The target of a limit, with the limit's variable in the replacement.
                ('["limit",["pow","x",2],"x","a"]', '"a","x"', '["pow","x",2]'),
                ('["limit",["pow","x",2],"x","a"]', '"a",["add","x",1]', '["pow",["add","x",1],2]'),
                ('["derivative",["mul","y","x"],"x"]', '"y","x"', '"x"')):
            with self.subTest(expression):
                reply = asked("substitute", expression, arguments)
                self.assertIn(('"expression":%s,' % found).encode("utf-8"), reply)
        with self.assertRaises(coding.Refused):
            build.put(coding.structure(["sum", ["div", 1, ["add", "y", "k"]], "k", 1, 3]), coding.Name("y"), coding.Name("k"))
        # One with another name goes in, and a number does.
        self.assertEqual(asked("substitute", '["sum",["div",1,["add","y",["mul",-1,"k"]]],"k",1,3]', '"y",1'),
                         coding.failure("does-not-converge"))
        self.assertEqual(build.names(coding.structure(["add", "a", ["matrix", ["b", 2], [["sin", "c"], ["decimal", 5, 1]]]])),
                         {"a", "b", "c"})
        # The variable something is taken over is not replaced, nor a name
        # that is another's.
        put = build.put(coding.structure(["add", ["sum", ["div", 1, "k"], "k", 1, "k"], ["div", 1, "k"], "j"]),
                        coding.Name("k"), 0)
        self.assertEqual(put, ["add", ["sum", ["div", 1, "k"], "k", 1, 0], ["div", 1, 0], "j"])
        self.assertEqual(asked("substitute", '["sum",["mul","a","k"],"k",1,3]', '"k",0'), exact('["mul",6,"a"]'))
        self.assertEqual(build.put(coding.structure(["matrix", ["x", ["decimal", 5, 1]], [["constant", "pi"], 2]]),
                                   coding.Name("x"), 7), ["matrix", [7, ["decimal", 5, 1]], [["constant", "pi"], 2]])

    def test_0_to_the_power_of_a_name_is_no_part_without_a_value(self):
        # SymPy writes 0^(−x) with its complex infinity to the power x.
        power = '["pow",0,["mul",-1,"x"]]'
        self.assertEqual(sympy.Pow(0, -sympy.Symbol("x")).base, sympy.zoo)
        self.assertEqual(asked("substitute", power, '"x",-1'), exact("0"))
        self.assertEqual(asked("substitute", power, '"x",1'), NO_VALUE)
        self.assertEqual(asked("determinant", '["matrix",[1,%s],[0,1]]' % power), exact("1"))
        self.assertEqual(asked("substitute", '["add",1,%s]' % power, '"x",-2'), exact("1"))
        self.assertEqual(asked("simplify", '["add",%s,["div",1,0]]' % power), NO_VALUE)

    def test_what_a_limit_or_a_sum_comes_to_is_held_as_a_typed_part_is(self):
        infinite, none = '["limit",["div",1,["pow","x",2]],"x",0]', '["limit",["div",1,"x"],"x",0]'
        far = '["limit","x","x",%s]' % INFINITY
        harmonic = '["sum",["div",1,"n"],"n",1,%s]' % INFINITY
        squares = '["sum",["div",1,["pow","n",2]],"n",1,%s]' % INFINITY
        improper = '["integral",["div",1,"x"],"x",1,%s]' % INFINITY
        # SymPy still has each of these before the limit or the sum is worked out.
        x = sympy.Symbol("x")
        self.assertEqual(0 * sympy.Limit(1 / x**2, x, 0), 0)
        self.assertEqual(sympy.Limit(x, x, sympy.oo) - sympy.Limit(x, x, sympy.oo), 0)
        # A limit that comes to ∞ is ∞ typed in what holds it: these were 0, 0 and 1.
        for expression in ('["mul",0,%s]' % infinite, '["add",%s,["mul",-1,%s]]' % (far, far),
                           '["div",%s,%s]' % (far, far), '["matrix",[1,["mul",0,%s]]]' % infinite):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), NO_VALUE)
        self.assertEqual(asked("approximate", '["mul",0,%s]' % infinite, "10"), NO_VALUE)
        # And what was right is as it was.
        for expression, found in (('["div",1,%s]' % infinite, "0"), ('["exp",["mul",-1,%s]]' % infinite, "0"),
                                  ('["add",%s,%s]' % (infinite, infinite), INFINITY),
                                  ('["mul","a",%s]' % infinite, '["mul",%s,"a"]' % INFINITY),
                                  ('["add",%s,["mul",-1,%s]]' % (squares, squares), "0"),
                                  ('["mul",2,%s]' % squares, '["div",["pow",["constant","pi"],2],3]'),
                                  ('["sum",["div",1,["pow","n",2]],"n",1,%s]' % far, '["div",["pow",["constant","pi"],2],6]')):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), exact(found))
        # One with no value gives the whole its own sentence: these were 0, 0, 0 and 1.
        for expression, key in (('["mul",0,%s]' % none, "limit-does-not-exist"),
                                ('["add",%s,["mul",-1,%s]]' % (harmonic, harmonic), "does-not-converge"),
                                ('["mul",0,%s]' % harmonic, "does-not-converge"),
                                ('["div",%s,%s]' % (improper, improper), "does-not-converge")):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), coding.failure(key))
        # One that is the whole of what is asked shows what it comes to.
        self.assertEqual(asked("limit", infinite), exact(INFINITY))
        self.assertEqual(asked("sum", harmonic), coding.failure("does-not-converge"))
        # One SymPy cannot work out says so when its turn comes, and a line of it and Approximate are decimals.
        undone = '["add",1,["integral",["pow","x","x"],"x",0,1]]'
        self.assertEqual(asked("expand", undone), coding.failure("no-antiderivative"))
        self.assertIn(b'"approximate":true', asked("simplify", undone))
        self.assertIn(b'"approximate":true', asked("approximate", undone, "10"))
        # One SymPy fails at, with a name in it, is left as it was: 0 times the sum of xⁿ is 0.
        powers = '["sum",["pow","x","n"],"n",0,%s]' % INFINITY
        self.assertEqual(asked("simplify", '["mul",0,%s]' % powers), exact("0"))
        self.assertEqual(asked("simplify", '["div",%s,%s]' % (powers, powers)), exact("1"))
        # Beside one that cannot be worked out nothing is written in for any, whichever is typed
        # first, and the reply is as it was: 0 times a limit that is ∞ is 0 there, and the sum of
        # 1/n, which does not converge, is not asked.
        sixth = '["div",["pow",["constant","pi"],2],6]'
        for expression, found in (('["add",%s,["mul",0,%s]]' % (squares, powers), exact(sixth)),
                                  ('["add",["mul",0,%s],%s]' % (powers, squares), exact(sixth)),
                                  ('["add",%s,["mul",0,%s],["div",1,%s]]' % (squares, powers, infinite), exact(sixth)),
                                  ('["add",["mul",0,%s],%s]' % (powers, infinite), exact(INFINITY)),
                                  ('["add",["mul",0,%s],["mul",0,%s]]' % (infinite, powers), exact("0")),
                                  ('["add",["mul",0,%s],["mul",0,%s]]' % (powers, infinite), exact("0")),
                                  ('["add",["mul",0,%s],%s,["mul",0,%s]]' % (powers, squares, harmonic), exact(sixth)),
                                  ('["add",["mul",0,%s],%s,["mul",0,%s]]' % (harmonic, squares, powers), exact(sixth)),
                                  # The product of n to ∞ over a limit that is ∞, which showed 0.
                                  ('["div",["product","n","n",1,%s],%s]' % (INFINITY, far),
                                   coding.failure("could-not-do-this"))):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), found)
        # SymPy's state is not put back for any of 20 of them: that it cannot tell whether the
        # sum of xⁿ converges is said without an error.
        with patch.attribute(state, "restore", lambda: restored.append(1)):
            restored = []
            self.assertEqual(asked("simplify", '["add",%s]' % ",".join(['["mul",0,%s]' % powers] * 20)), exact("0"))
        self.assertEqual(restored, [])
        # Asked for itself it says what it said: by the operation, as any error of SymPy's.
        self.assertEqual(asked("simplify", powers), coding.failure("could-not-do-this"))
        self.assertEqual(asked("solve", '["eq","y",["add",1,%s]]' % powers.replace('"x"', '"y"'), '"y"'),
                         coding.failure("cannot-solve"))
        # Substitute says what the typed expression says of a limit of an integral or a sum: each was ∞.
        self.assertEqual(asked("substitute", '["integral",["div",1,"t"],"t",1,"x"]', '"x",%s' % INFINITY),
                         coding.failure("does-not-converge"))
        self.assertEqual(asked("substitute", '["sum","n","n",1,"x"]', '"x",%s' % INFINITY),
                         coding.failure("does-not-converge"))
        self.assertEqual(asked("substitute", '["sum","k","k",1,"n"]', '"n",3'), exact("6"))
        self.assertEqual(asked("substitute", '["limit",["div",1,["pow","x",2]],"x","a"]', '"a",0'), NO_VALUE)
        # One that comes to a finite number is that number typed: each of these was 1, 0, 0, 1, 0 and 0.
        small, nothing = '["limit",["exp",["mul",-1,"x"]],"x",%s]' % INFINITY, '["integral","x","x",-1,1]'
        sinc = '["limit",["div",["sin","x"],"x"],"x",0]'
        for expression, found in (('["div",%s,%s]' % (small, small), NO_VALUE),
                                  ('["mul",0,["div",5,%s]]' % small, NO_VALUE),
                                  ('["div",1,["div",1,["limit-right",["mul","x",["ln","x"]],"x",0]]]', NO_VALUE),
                                  ('["div",%s,%s]' % (nothing, nothing), NO_VALUE),
                                  ('["mul",0,["div",1,["add",%s,-1]]]' % sinc, NO_VALUE),
                                  ('["mul",0,["atanh",%s]]' % sinc, NOT_FINITE),
                                  ('["add",%s,%s]' % (small, sinc), exact("1")),
                                  ('["mul","a",%s]' % squares, exact('["div",["mul",["pow",["constant","pi"],2],"a"],6]'))):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), found)
        # One whose value has a name in it stays. An infinity that is not real is no value: the
        # sum of i·n does not converge, alone or times 0.
        checks = check.Checks(check.Points(check.SEED))
        named = coding.structure(["mul", 0, ["integral", ["mul", "a", "x"], "x", 0, 1]])
        self.assertEqual(templates.placed(named, checks), named)
        unreal = '["sum",["mul",["constant","i"],"n"],"n",1,%s]' % INFINITY
        for expression in (unreal, '["mul",0,%s]' % unreal):
            self.assertEqual(asked("simplify", expression), coding.failure("does-not-converge"))
        # A template is worked out once for a request, however often it is asked, and what it
        # came to is written in.
        checks = check.Checks(check.Points(check.SEED))
        structure = coding.structure(["mul", 2, ["sum", ["div", 1, ["pow", "n", 2]], "n", 1, ["constant", "infinity"]]])
        self.assertEqual(templates.placed(structure, checks), ["mul", 2, ["div", ["pow", ["constant", "pi"], 2], 6]])
        (template, found), = checks.worked.items()
        self.assertEqual(found, sympy.pi**2 / 6)
        with patch.attribute(templates, "_worked", None):
            self.assertEqual(templates.settle(2 * template, checks), sympy.pi**2 / 3)
        self.assertEqual(templates.placed(coding.structure(["add", 1, ["limit-right", ["ln", "x"], "x", 0]]), checks),
                         ["add", 1, ["mul", -1, ["constant", "infinity"]]])
        # tanh ∞ is 1, a finite part, and atanh of it has no finite value.
        self.assertEqual(asked("simplify", '["atanh",["tanh",%s]]' % INFINITY), NOT_FINITE)
        # And 0 or ∞ put for x where SymPy had cancelled x as the expression was built.
        for expression, number in (('["div","x","x"]', "0"), ('["add","x",["mul",-1,"x"]]', INFINITY),
                                   ('["mul",0,"x"]', INFINITY), ('["mul","x",["div",1,"x"]]', "0"),
                                   ('["div",["pow","x",2],"x"]', INFINITY)):
            with self.subTest(expression):
                self.assertEqual(asked("substitute", expression, '"x",%s' % number), NO_VALUE)

    def test_each_template_is_worked_out_once_for_a_request(self):
        worked, own = [], templates._worked

        def counted(template, checks):
            worked.append(template)
            return own(template, checks)

        def count(operation, expression, arguments=""):
            del worked[:]
            reply = asked(operation, expression, arguments)
            return len(worked), reply
        # ∫₀¹ xˣ dx and ∫₀¹ x²ˣ dx, which SymPy cannot do, and the sum of 1/n², which it can.
        first, second = '["integral",["pow","x","x"],"x",0,1]', '["integral",["pow","x",["mul",2,"x"]],"x",0,1]'
        squares = '["sum",["div",1,["pow","n",2]],"n",1,%s]' % INFINITY
        cannot = coding.failure("no-antiderivative")
        with patch.attribute(templates, "_worked", counted):
            # One that cannot be done is tried once, alone, in an equation and inside another.
            tried, reply = count("simplify", '["add",1,%s]' % first)
            self.assertEqual(tried, 1)
            self.assertIn(b'"approximate":true', reply)
            self.assertEqual(count("expand", '["mul",2,["add",1,%s]]' % first), (1, cannot))
            self.assertEqual(count("simplify", '["sum",["mul","k",%s],"k",1,3]' % first), (1, cannot))
            self.assertEqual(count("simplify", '["sum",["mul","k",["sum",["mul","j",%s],"j",1,2]],"k",1,3]' % first), (1, cannot))
            # Approximate stops at the first it cannot do and works the whole in decimals, as
            # before: the second is not tried, in either order.
            for expression in ('["add",%s,%s]' % (first, second), '["add",%s,%s]' % (second, first)):
                tried, reply = count("approximate", expression, "10")
                self.assertEqual(tried, 1)
                self.assertIn(b'"approximate":true', reply)
            # One that can be done is worked out once, however often it is typed.
            self.assertEqual(count("simplify", '["add",%s,["mul",%s,%s]]' % (squares, squares, squares))[0], 1)
            self.assertEqual(count("simplify", '["add",%s,["mul",0,%s]]' % (squares, squares))[0], 1)
            # Substitute works one with the name in it out once, and once more with the
            # replacement in place where that is small: 100000 for a in 1 + ∫₀¹ tᵃ dt is put
            # into the answer with a in it. One with no name in it is not worked out again.
            power = '["add",1,%s,["integral",["pow","t","a"],"t",0,1]]' % squares
            self.assertEqual(count("substitute", power, '"a",2')[0], 3)
            tried, reply = count("substitute", power, '"a",100000')
            self.assertEqual((tried, reply), (2, exact('["add",["div",100002,100001],["div",["pow",["constant","pi"],2],6]]')))
            self.assertEqual(count("substitute", power, '"a",["pow",10,6]')[0], 2)
        limit = coding.structure(["limit", ["pow", "t", "a"], "t", ["constant", "infinity"]])
        summed = coding.structure(["sum", ["limit", ["pow", "t", "a"], "t", 0], "n", 1, 3])
        whole = coding.structure(["integral", ["pow", "t", "a"], "t", 0, 1])
        name = coding.structure("a")

        def small(replacement, structure=limit):
            return templates.is_small(coding.structure(replacement), name, structure)

        self.assertTrue(small(["constant", "infinity"]))
        self.assertTrue(small(["mul", -1, ["decimal", 314159, 5]]))
        self.assertTrue(small(["add", "y", 1000]))
        self.assertTrue(small(["limit", "t", "t", ["constant", "infinity"]]))
        self.assertFalse(small(["pow", 10, 6]))
        # 20 either way where the name stands in limits alone, and 6 inside a sum, a product or
        # an integral, whatever else holds it there.
        self.assertTrue(small(-20))
        self.assertFalse(small(-21))
        for structure in (summed, whole, coding.structure(["add", limit, ["product", "a", "n", 1, 2]])):
            self.assertTrue(small(6, structure))
            self.assertFalse(small(["div", 13, 2], structure))
            self.assertFalse(small(-7, structure))
        self.assertTrue(small(20, coding.structure(["add", limit, ["sum", "b", "n", 1, 2]])))
        with patch.attribute(templates, "_worked", counted):
            # 6 for a is put into the sum of nᵃ/2ⁿ with a in place, and 7 is not.
            series = '["sum",["div",["pow","n","a"],["pow",2,"n"]],"n",1,%s]' % INFINITY
            less = '["add",%s,["mul",-1,%s]]' % (series, series)
            self.assertEqual(count("substitute", less, '"a",6'), (2, exact("0")))
            self.assertEqual(count("substitute", less, '"a",7'), (1, exact("0")))
            # 10 and 20 for x are put into the limit of tˣ towards ∞, which is ∞ less ∞; 21 is not.
            grows = '["limit",["pow","t","x"],"t",%s]' % INFINITY
            less = '["add",%s,["mul",-1,%s]]' % (grows, grows)
            self.assertEqual(count("substitute", less, '"x",10'), (2, coding.failure("not-defined")))
            self.assertEqual(count("substitute", less, '"x",20'), (2, coding.failure("not-defined")))
            self.assertEqual(count("substitute", less, '"x",21'), (1, exact("0")))
            # A solve that is asked again over the real numbers keeps what the sum came to.
            # What the sum came to is typed in before solve is asked, so it is not worked out again
            # though SymPy's state is put back between.
            tried, reply = count("solve", '["eq",["abs","y"],["sum",["pow",2,["mul",-1,"n"]],"n",1,%s]]' % INFINITY, '"y"')
            self.assertEqual(tried, 1)
            self.assertEqual(reply, b'{"version":5,"forms":[{"expression":["list",["eq","y",-1],["eq","y",1]],'
                             b'"approximate":false}],"checked":"symbolically","remarks":["real-solutions-only"]}')
            # The arguments are counted before anything is worked out.
            self.assertEqual(count("differentiate", '["add",1,%s]' % first), (0, coding.failure("arguments-do-not-fit")))
            harmonic = '["sum",["div",1,"n"],"n",1,%s]' % INFINITY
            self.assertEqual(count("simplify", '["mul",0,%s]' % harmonic, '"x"'), (0, coding.failure("arguments-do-not-fit")))
        # A limit from the right at a limit that is ∞ is refused as it is built with ∞ typed in:
        # beside the sum of zⁿ, which cannot be worked out, the reply is what it was, whichever
        # is typed first.
        powers = '["mul",0,["sum",["pow","z","n"],"n",0,%s]]' % INFINITY
        nested = '["limit-right",["div",1,"y"],"y",["limit","t","t",%s]]' % INFINITY
        for expression in ('["add",1,%s,%s]' % (nested, powers), '["add",%s,1,%s]' % (powers, nested)):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), exact("1"))
        # What SymPy fails at as the expression is built ends the request there, once: it is not
        # built a second time for the operation.
        built = []

        def failing(structure, held=False, root=None):
            built.append(structure)
            raise RecursionError
        with patch.attribute(build, "build", failing):
            self.assertEqual(asked("simplify", '["add",1,%s]' % squares), coding.failure("too-large"))
        self.assertEqual(len(built), 1)
        # What is refused as it is built is refused, and SymPy's state is not put back for it.
        with patch.attribute(state, "restore", lambda: self.fail("restored")):
            self.assertEqual(asked("simplify", '["add",1,["sum","n",3,1,2]]'), coding.failure("could-not-do-this"))

    def test_infinity_that_is_typed_is_worked_with(self):
        for expression, found in (
                ('["div",1,%s]' % INFINITY, "0"), ('["exp",%s]' % MINUS_INFINITY, "0"),
                ('["atan",%s]' % INFINITY, HALF_PI), ('["add",%s,1]' % INFINITY, INFINITY),
                ('["exp",%s]' % INFINITY, INFINITY), (INFINITY, INFINITY), (MINUS_INFINITY, MINUS_INFINITY),
                ('["mul",2,%s]' % MINUS_INFINITY, MINUS_INFINITY)):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), exact(found))
        for expression in ('["add",%s,%s]' % (INFINITY, MINUS_INFINITY), '["mul",0,%s]' % INFINITY,
                           '["div",%s,%s]' % (INFINITY, INFINITY)):
            with self.subTest(expression):
                self.assertEqual(asked("simplify", expression), NO_VALUE)

    def test_infinity_is_a_limit_and_an_answer(self):
        for operation, expression, found in (
                ("limit", '["limit",["pow",["add",1,["div",1,"x"]],"x"],"x",%s]' % INFINITY, '["constant","e"]'),
                ("simplify", '["integral",["exp",["mul",-1,"x"]],"x",0,%s]' % INFINITY, "1"),
                ("simplify", '["integral",["exp","x"],"x",%s,0]' % MINUS_INFINITY, "1"),
                ("sum", '["sum",["div",1,["pow","n",2]],"n",1,%s]' % INFINITY, '["div",["pow",["constant","pi"],2],6]'),
                # An answer of ∞ is shown, and is worked with as ∞ typed is.
                ("limit", '["limit",["div",1,["pow","x",2]],"x",0]', INFINITY),
                ("limit", '["limit",["exp","x"],"x",%s]' % INFINITY, INFINITY),
                ("limit", '["limit-right",["ln","x"],"x",0]', MINUS_INFINITY),
                ("simplify", '["add",1,["limit-right",["ln","x"],"x",0]]', MINUS_INFINITY),
                ("simplify", '["div",1,["limit",["div",1,["pow","x",2]],"x",0]]', "0")):
            with self.subTest(expression):
                self.assertEqual(asked(operation, expression), exact(found))
        self.assertEqual(asked("sum", '["sum",["div",1,"n"],"n",1,%s]' % INFINITY), coding.failure("does-not-converge"))
        self.assertEqual(asked("simplify", '["integral",["div",1,"x"],"x",1,%s]' % INFINITY),
                         coding.failure("does-not-converge"))

    def test_an_expression_with_no_value_at_one_number_only_is_as_it_was(self):
        cotangent = '["div",1,["tan","x"]]'
        # 1 over something is never 0, and where tan x has no value neither has this.
        self.assertEqual(asked("solve", '["eq",%s,0]' % cotangent, '"x"'), coding.failure("no-solution"))
        self.assertEqual(asked("differentiate", cotangent, '"x"'), exact(
            '["div",["add",["mul",-1,["pow",["tan","x"],2]],-1],["pow",["tan","x"],2]]', "no"))
        self.assertEqual(asked("series", cotangent, '"x",3'), exact(
            '["add",["div",["mul",-1,["pow","x",3]],45],["div",["mul",-1,"x"],3],["div",1,"x"]]'))
        self.assertEqual(asked("simplify", '["div",1,["div",1,"x"]]'), exact('"x"'))
        # And nothing is worked out as it is built for the gaps of an equation.
        typed = build.as_typed(coding.structure(["div", 1, ["div", 1, 0]]))
        self.assertFalse(typed.has(sympy.zoo))


if __name__ == "__main__":
    unittest.main()
