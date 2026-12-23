"""An expression that holds a part with no value has none, whatever holds
the part: SymPy takes 6/0 for an infinity it can work with, and 1 over that
for 0. ∞ that is typed, and the ∞ a limit comes to, are still worked with."""

import unittest

import bridge
import sympy

from bridge import build, coding
from bridge.sentences import Failed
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
    return ('{"version":3,"forms":[{"expression":%s,"approximate":false}],"checked":"%s"}'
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
        self.assertEqual(bridge.reply(('{"version":3,"forms":%s}' % OVER_NOTHING).encode("utf-8")), NO_VALUE)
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
        self.assertEqual(asked("substitute", '["sum",["div",1,["add","y",["mul",-1,"k"]]],"k",1,3]', '"y",1'), NO_VALUE)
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

    def test_what_a_limit_or_a_sum_comes_to_is_not_held_to_this(self):
        # Each as it was: SymPy works with what one comes to.
        infinite = '["limit",["div",1,["pow","x",2]],"x",0]'
        self.assertEqual(asked("simplify", '["mul",0,%s]' % infinite), exact("0"))
        self.assertEqual(asked("simplify", '["div",%s,%s]' % (infinite, infinite)), exact("1"))
        self.assertEqual(asked("substitute", '["integral",["div",1,"t"],"t",1,"x"]', '"x",%s' % INFINITY),
                         exact(INFINITY))
        self.assertEqual(asked("substitute", '["limit",["div",1,["pow","x",2]],"x","a"]', '"a",0'), NO_VALUE)
        # tanh ∞ is 1, a finite part, and atanh of it has no finite value.
        self.assertEqual(asked("simplify", '["atanh",["tanh",%s]]' % INFINITY), NOT_FINITE)
        # And 0 or ∞ put for x where SymPy had cancelled x as the expression was built.
        for expression, number in (('["div","x","x"]', "0"), ('["add","x",["mul",-1,"x"]]', INFINITY),
                                   ('["mul",0,"x"]', INFINITY), ('["mul","x",["div",1,"x"]]', "0"),
                                   ('["div",["pow","x",2],"x"]', INFINITY)):
            with self.subTest(expression):
                self.assertEqual(asked("substitute", expression, '"x",%s' % number), NO_VALUE)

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
        self.assertEqual(asked("solve", '["eq",%s,0]' % cotangent, '"x"'), coding.failure("cannot-solve"))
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
