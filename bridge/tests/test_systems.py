"""Linear equations in several unknowns, asked as the app asks them (bridge/systems.py)."""

import json
import unittest

import bridge
from bridge import cases, coding, decide, linear, places, state, systems
from bridge.tests import fixture, patch
from bridge.tests.test_state import stopped

SAID = {"eq": "=", "ne": "≠"}


def request(rows, unknowns):
    """The bytes that ask for some unknowns of equations given as structures in JSON."""
    rows = [json.loads(row) for row in rows]
    expression = ["system", *rows] if len(rows) > 1 else rows[0]
    argument = ["list", *unknowns] if len(unknowns) > 1 else unknowns
    return json.dumps({"version": coding.VERSION, "operation": "solve", "expression": expression, "arguments": [argument]},
                      separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def asked(rows, unknowns="xy"):
    """What is said of equations: the key of a sentence, or each case in short, `others` last where some are left out."""
    replied = json.loads(bridge.reply(request(rows, unknowns)))
    if "failed" in replied:
        return replied["failed"]
    said = []
    for case in replied["cases"]:
        where = " and ".join("%s %s %s" % (text(one[1]), SAID[one[0]], text(one[2])) for one in case.get("where", []))
        said.append((where, case.get("failed") or solved(case["forms"][0]["expression"])))
    return said + ["others"] * ("others" in replied)


def solved(form):
    return ", ".join(text(one[2]) for one in (form[1:] if form[0] == "system" else [form]))


def text(part):
    if not isinstance(part, list):
        return str(part)
    head, *parts = part
    if head == "free":
        return "t%d" % parts[0]
    if head == "constant":
        return parts[0]
    signs = {"add": " + ", "mul": "·", "div": "/", "pow": "^"}
    return "(%s)" % signs[head].join(map(text, parts)) if head in signs else "%s(%s)" % (head, ", ".join(map(text, parts)))


def eq(left, right):
    return '["eq",%s,%s]' % (left, right)


def term(times, name):
    return '["mul",%s,"%s"]' % (times, name)


def total(*terms):
    return '["add",%s]' % ",".join(terms)


X, Y, Z, A, B = '"x"', '"y"', '"z"', '"a"', '"b"'
PLUS, MINUS = total(X, Y), total(X, term(-1, "y"))
# Ten equations in ten unknowns with √2, √3 and π in each, which take some seconds.
LONG = [eq(total(*('["mul",["add",%d,["mul",%d,["sqrt",2]],["mul",%d,["sqrt",3]],["mul",%d,["constant","pi"]]],"%s"]' % (
    *(pow(7 * row + place + 2, power, 101) % 9 + 1 for power in (5, 7, 11, 13)), name) for place, name in enumerate("pqrsuvwxyz"))),
           row + 1) for row in range(10)]


class _Counted:
    """linear.Kinds, with the highest degree there is in each polynomial it makes."""

    def __init__(self, kinds):
        self.kinds, self.degrees = kinds, [0]

    def __call__(self, *given):
        made = self.kinds(*given)
        quotient = made.quotient

        def noted(value):
            found = quotient(value)
            self.degrees += [max(counts) for polynomial in found for counts in polynomial]
            return found
        made.quotient = noted
        return made


class SystemsTests(unittest.TestCase):
    def test_no_solution_one_and_no_end_of_them_are_told_apart(self):
        self.assertEqual(asked([eq(PLUS, 3), eq(MINUS, 1)]), [("", "2, 1")])
        self.assertEqual(asked([eq(PLUS, 3), eq(PLUS, 4)]), [("", "no-solution")])
        self.assertEqual(asked([eq(PLUS, 3), eq(total(term(2, "x"), term(2, "y")), 6)]), [("", "(3 + (-1·t1)), t1")])
        self.assertEqual(asked([eq(X, X), eq(Y, Y)]), [("", "every-number")])
        # More equations than unknowns, and fewer.
        self.assertEqual(asked([eq(PLUS, 3), eq(MINUS, 1), eq(X, 2)]), [("", "2, 1")])
        self.assertEqual(asked([eq(PLUS, 3), eq(MINUS, 1), eq(X, 1)]), [("", "no-solution")])
        self.assertEqual(asked([eq(PLUS, 3)], "xyz"), [("", "(3 + (-1·t1)), t1, t2")])

    def test_what_is_no_sum_of_whole_numbers_is_exact(self):
        self.assertEqual(asked([eq(total('["mul",["sqrt",2],"x"]', '["mul",["sqrt",3],"y"]'), '["sqrt",6]'), eq(Y, 1)]),
                         [("", "(sqrt(3) + ((-1·sqrt(6))/2)), 1")])
        self.assertEqual(asked([eq(PLUS, '["ln",6]'), eq(MINUS, '["ln",2]')]), [("", "(ln(12)/2), (ln(3)/2)")])
        # ln 6 − ln 2 − ln 3 is 0, so there is one equation for y and none for x.
        nothing = total('["ln",6]', '["mul",-1,["ln",2]]', '["mul",-1,["ln",3]]')
        self.assertEqual(asked([eq(total('["mul",%s,"x"]' % nothing, Y), 1), eq(term(2, "y"), 2)]), [("", "t1, 1")])
        self.assertEqual(asked([eq(total('["mul",%s,"x"]' % nothing, Y), 1), eq(term(2, "y"), 3)]), [("", "no-solution")])

    def test_where_a_letter_decides_each_case_is_worked_out(self):
        self.assertEqual(asked([eq(total(term(A, "x"), term(1, "y")), 1), eq(PLUS, 2)]),
                         [("a ≠ 1", "(-1/(a + -1)), (((2·a) + -1)/(a + -1))"), ("a = 1", "no-solution")])
        self.assertEqual(asked([eq(term(A, "x"), B), eq(Y, 1)]),
                         [("a ≠ 0", "(b/a), 1"), ("a = 0 and b ≠ 0", "no-solution"), ("a = 0 and b = 0", "t1, 1")])
        # Of a letter that is never what would decide nothing is said.
        never = '["add",["pow","a",2],2]'
        self.assertEqual(asked([eq(total('["mul",%s,"x"]' % never, term(1, "y")), 0), eq(PLUS, 0)]), [("", "0, 0")])

    def test_a_number_that_is_0_and_does_not_look_it_does_not_hide_what_decides(self):
        # It is a − 1 that is 0 at a = 1, as sin 2 − 2·sin 1·cos 1 is 0.
        nothing = total('["sin",2]', '["mul",-2,["sin",1],["cos",1]]')
        found = asked([eq('["mul",%s,"x"]' % total('["mul",%s,["pow","a",2]]' % nothing, A, "-1"), 1), eq(Y, 1)])
        self.assertEqual([where for where, _ in found], ["a ≠ 1", "a = 1"])
        self.assertEqual(found[1][1], "no-solution")
        # And one that is not told from 0 refuses the whole.
        hidden = total('["atan",1]', '["atan",2]', '["atan",3]', '["mul",-1,["constant","pi"]]')
        self.assertEqual(asked([eq('["mul",%s,"x"]' % total('["mul",%s,"a"]' % hidden, "1"), 1), eq(Y, 1)]), "could-not-do-this")

    def test_a_letter_is_a_real_number_and_what_has_it_in_need_not_be_one(self):
        self.assertEqual(asked([eq('["mul",["add",["sqrt","a"],["mul",-2,["constant","i"]]],"x"]', 1), eq(Y, 1)])[1],
                         ("a = -4", "no-solution"))
        self.assertEqual(asked([eq('["mul",["add","a",["constant","i"]],"x"]', 1), eq(Y, 1)]), [("", "(1/(a + i)), 1")])

    def test_each_answer_written_by_hand_to_linear_equations_is_the_one_given(self):
        held = 0
        for name, values in fixture.sections()["answers"]:
            question = coding.request(values["asked"])
            replied, wanted = json.loads(bridge.reply(values["asked"])), json.loads(values["answer"])
            several = question[2] and len((cases.unknowns(question[2][0]) or [[], None])[0]) > 1
            if not several and question[1][0] != "system" or replied.get("failed") == "cannot-solve":
                continue
            with self.subTest(name):
                held += 1
                self.assertEqual(sorted(map(json.dumps, replied["cases"])), sorted(map(json.dumps, wanted["cases"])))
                self.assertEqual("others" in replied, "others" in wanted)
        self.assertGreaterEqual(held, 5)

    def test_where_an_equation_has_no_value_is_a_case_that_says_so(self):
        self.assertEqual(asked([eq('["div","x","a"]', 1), eq(MINUS, 0)]), [("a ≠ 0", "a, a"), ("a = 0", "not-defined")])
        self.assertEqual(asked([eq('["div","x",["add",2,-2]]', 1), eq(MINUS, 0)]), [("", "not-defined")])
        self.assertEqual(asked([eq('["div","x",0]', 1), eq(MINUS, A)]), [("", "not-defined")])
        self.assertEqual(asked([eq('["mul",["ln","a"],"x"]', 0), eq(Y, 1)]),
                         [("a ≠ 0 and a ≠ 1", "0, 1"), ("a = 1", "t1, 1"), ("a = 0", "not-defined")])

    def test_the_cases_not_worked_out_are_said_to_be_left_out(self):
        found = asked([eq('["mul",["sin","a"],"x"]', 1), eq(Y, 1)])
        self.assertEqual(found, [("sin(a) ≠ 0", "(1/sin(a)), 1"), "others"])
        with patch.attribute(places, "MOST_WORKED", 1):
            self.assertEqual(asked([eq(term(A, "x"), 1), eq(Y, 1)]), [("a ≠ 0", "(1/a), 1"), "others"])

    def test_a_line_with_0_to_a_power_with_a_letter_in_it_is_not_said_to_have_no_value(self):
        # x/(1 − 0⁻ⁿ) = c is x = c where n is below 0.
        turned = '["pow",0,["mul",-1,"n"]]'
        self.assertEqual(asked([eq('["div","x",["add",1,["mul",-1,%s]]]' % turned, '"c"'), eq(Y, 1)]), "cannot-solve")

    def test_what_is_not_linear_in_the_unknowns_is_not_solved(self):
        for one in ('["mul","x","y"]', '["pow","x",2]', '["div","x","y"]', '["sqrt","x"]', '["sin","y"]', '["pow",2,"x"]',
                    '["pow",["add","x",1],-1]'):
            with self.subTest(one):
                self.assertEqual(asked([eq(one, 1), eq(PLUS, 3)]), "cannot-solve")
        self.assertEqual(asked(['["lt","x",1]', eq(PLUS, 3)]), "cannot-solve")
        # What cancels is not there: (x + 1)² − x² is 2x + 1.
        self.assertEqual(asked([eq('["add",["pow",["add","x",1],2],["mul",-1,["pow","x",2]]]', 5), eq(PLUS, 3)]), [("", "2, 1")])
        # And what may not cancel is not linear.
        self.assertEqual(asked([eq(total('["mul","a",["pow","x",2]]', X), 5), eq(PLUS, 3)]), "cannot-solve")

    def test_an_integral_of_numbers_is_said_to_be_checked_as_it_was(self):
        def rows(upper):
            return [eq('["mul",["integral","t","t",0,%s],"x"]' % upper, 1), eq(Y, 1)]
        self.assertEqual(asked(rows(2)), [("", "(1/2), 1")])
        self.assertEqual(asked(rows(A)), [("a ≠ 0", "(2/(a^2)), 1"), "others"])
        self.assertIn(b'"checked":"symbolically"', bridge.reply(request(rows(2), "xy")))
        with patch.attribute(systems.templates, "settle", lambda value, checks: checks.passed.append("numerically") or value):
            self.assertIn(b'"checked":"numerically"', bridge.reply(request([eq(PLUS, 3), eq(MINUS, 1)], "xy")))

    def test_what_a_template_runs_over_is_no_letter_though_one_is_typed_beside_it(self):
        for name in "atxy":
            for part, comes_to in (('["integral",["div",1,"%s"],"%s",1,2]', "ln(2)"), ('["sum",["div",1,"%s"],"%s",1,3]', "(11/6)"),
                                   ('["product",["div","%s",["add","%s",1]],"%s",1,3]', "(1/4)"),
                                   ('["limit",["div",["sin","%s"],"%s"],"%s",0]', "1"),
                                   ('["limit-right",["div",["abs","%s"],"%s"],"%s",0]', "1")):
                part = part.replace("%s", name)
                with self.subTest(part):
                    self.assertEqual(asked([eq(X, part), eq(Y, A)]), [("", comes_to + ", a")])
        self.assertEqual(asked([eq(total(term(A, "x"), Y), '["integral",["div",1,"a"],"a",1,2]'), eq(PLUS, 1)])[1], ("a = 1", "no-solution"))

    def test_nothing_sure_is_said_of_a_letter_in_a_template_that_it_does_not_run_over(self):
        beside_0 = '["limit",["div",["sin","t"],["add","t","a"]],"t",0]'
        waved = '["integral",["div",1,["add",1,["pow",["mul","a","t"],2]]],"t",0,1]'
        cancels = '["limit",["div",["add",["pow","t",2],-1],["add","t",-1]],"t","a"]'
        apart = '["sum",["div",1,["add",["pow","k",2],["mul",-1,["pow","a",2]]]],"k",1,2]'
        same = '["integral",["div","a",["mul","a","t"]],"t",1,2]'
        for one, wanted in (
                # sin t/(t + a) is 1 at 0 where a is 0, and is 0 there where it is not.
                (eq(X, total("1", beside_0)), "1, 3"), (eq(X, '["mul",2,%s]' % beside_0), "0, 3"), (eq(X, total("1", same)), "(ln(2) + 1), 3"),
                (eq('["mul",%s,"x"]' % total("1", beside_0), 1), "1, 3"),
                # Each has a value at every a that its place leaves out, but for a = 0 in the last two.
                (eq('["div","x",%s]' % waved, 1), "(atan(a)/a), 3"), (eq(X, '["div",1,%s]' % cancels), "(1/(a + 1)), 3"),
                (eq(X, '["integral",["div","t","a"],"t",0,1]'), "(1/(2·a)), 3"),
                (eq('["mul",["ln",["integral",["div","t","a"],"t",0,1]],"x"]', 1), "(1/")):
            with self.subTest(one):
                (where, said), *rest = asked([one, eq(Y, 3)])
                self.assertEqual(rest, ["others"])
                self.assertIn("a ≠ ", where)
                self.assertIn(wanted, said)
        self.assertEqual(asked([eq('["div","x",%s]' % apart, 1), eq(Y, 1)])[1:], ["others"])
        # A letter that is in none is worked as it is anywhere else.
        said = asked([eq(total(term(B, "x"), Y), same), eq(PLUS, 1)])
        self.assertEqual([where for where, _ in said[:-1]], ["a ≠ 0 and b ≠ 1", "b = 1 and a ≠ 0"])

    def test_what_an_open_template_comes_to_is_refused_where_nothing_shows_a_letter_that_may_decide(self):
        for part in ('["integral",["div",1,["add","t","a"]],"t",0,1]', '["sum","k","k",1,"a"]', '["integral","t","t"]',
                     '["limit",["div",["pow","t",2],["add",["mul","a","t"],["pow","t",2]]],"t",0]',
                     '["integral","s","s",0,["integral",["div",1,"t"],"t",1,"a"]]'):
            for one in (part, total("1", part), '["div",1,%s]' % part):
                with self.subTest(one):
                    self.assertEqual(asked([eq(X, one), eq(Y, 3)]), "cannot-solve")
        many = '["sum",["div",1,["add","k","a"]],"k",1,100]'
        self.assertEqual(asked([eq('["div","x",%s]' % many, 1), eq(Y, 1)]), "too-large")

    def test_0_to_the_power_of_0_is_1(self):
        self.assertEqual(asked([eq(X, '["pow","a",0]'), eq(Y, 1)]), [("", "1, 1")])
        self.assertEqual(asked([eq(X, '["sum",["pow","a","k"],"k",0,2]'), eq(Y, 1)]), [("", "((a^2) + a + 1), 1"), "others"])
        self.assertEqual(asked([eq(X, '["pow","a",-1]'), eq(Y, 1)]), [("a ≠ 0", "(1/a), 1"), ("a = 0", "not-defined")])
        # Where a is 0 it turns on b.
        self.assertEqual(asked([eq(X, '["pow","a","b"]'), eq(Y, 1)]), [("a ≠ 0", "(a^b), 1"), "others"])

    def test_decays_are_worked_as_letters_are_and_what_is_so_of_them_is_seen(self):
        def decay(count, times=None, base='["constant","e"]'):
            return '["pow",%s,["decimal",%d,3]]' % (base, count) if times is None else '["mul",%s,["pow",%s,["decimal",%d,3]]]' % (
                times, base, count)
        with patch.attribute(linear, "Kinds", counted := _Counted(linear.Kinds)):
            rows = [eq(total(X, term(decay(-693), "y")), 1), eq(total(term(A, "x"), term(2, "y")), 3)]
            self.assertEqual([where for where, _ in asked(rows)], ["a ≠ (2·exp((693/1000)))", "a = (2·exp((693/1000)))"])
            self.assertLess(max(counted.degrees), 3)
        for base in ('["constant","e"]', "2", "10"):
            # e^(−1.386) is the square of e^(−0.693), and the second equation is the first a time later.
            rows = [eq(total(X, term(decay(-693, base=base), "y")), 1),
                    eq(total(term(decay(-693, base=base), "x"), term(decay(-1386, base=base), "y")), decay(-693, base=base))]
            with self.subTest(base):
                self.assertEqual(len(asked(rows)), 1)
                self.assertIn("t1", asked(rows)[0][1])
                again = eq(total(term(decay(-693, base=base), "x"), term(decay(-1386, base=base), "y")), 1)
                self.assertEqual(asked([rows[0], again]), [("", "no-solution")])

    def test_a_letter_is_given_by_a_root_of_a_decay(self):
        def decay(count):
            return '["pow",["constant","e"],["decimal",%d,3]]' % count
        for power, number, wanted in ((1, decay(-693), 1), (3, decay(-693), 1), (2, decay(-693), 2),
                                      (3, '["mul",-1,%s]' % decay(-693), 1), (2, '["mul",-1,%s]' % decay(-693), 0)):
            rows = [eq('["mul",["add",["pow","a",%d],["mul",-1,%s]],"x"]' % (power, number), 1), eq(Y, 1)]
            with self.subTest(power, number=number):
                said = asked(rows)
                self.assertNotIn("others", said)
                self.assertEqual([one for _, one in said].count("no-solution"), wanted)

    def test_a_solution_past_the_statements_of_a_case_is_there_and_is_the_first(self):
        def row(letters):
            return eq(total(*('["div","%s","%s"]' % pair for pair in zip("xyz", letters))), 1)
        first, *_ = asked([row("abc"), row("dfg"), row("hkm")], "xyz")
        self.assertIn("(a·b·c·d·f·g·h·k·m) ≠ 0", first[0])
        self.assertNotIn(first[1], ("not-defined", "no-solution"))

    def test_what_is_no_equation_does_not_fit(self):
        for one in ("3", '"x"', '["add","x","y"]', '["constant","pi"]', '["matrix",[1,"x"]]'):
            for unknowns in ("x", "xy"):
                with self.subTest(one, unknowns=unknowns):
                    self.assertEqual(asked([one], unknowns), "arguments-do-not-fit")
        self.assertEqual(asked(["3", eq(X, 1)]), "arguments-do-not-fit")

    def test_an_equation_of_matrices_is_one_for_each_entry(self):
        self.assertEqual(asked([eq('["mul",["matrix",[1,2]],"x"]', '["matrix",["y",6]]')]), [("", "3, 3")])
        self.assertEqual(asked([eq('["matrix",[1,2]]', '["matrix",[1,2]]'), eq(Y, 1)]), [("", "t1, 1")])
        for row in (eq('["mul",["matrix",[1,2]],"x"]', 1), eq(X, '["matrix",[1]]')):
            with self.subTest(row):
                self.assertEqual(asked([row, eq(Y, 1)]), "shapes-do-not-fit")

    def test_a_divisor_that_is_0_whatever_the_letter_is_has_no_value(self):
        nothing = '["add",["sin",["mul",2,"a"]],["mul",-2,["sin","a"],["cos","a"]]]'
        self.assertEqual(asked([eq('["div","x",%s]' % nothing, 1), eq(Y, 1)]), [("", "not-defined")])

    def test_an_answer_longer_than_a_reply_may_be_is_too_large(self):
        with patch.attribute(cases, "encoded", lambda *_: b" " * (coding.MAXIMUM_BYTES + 1)):
            self.assertEqual(asked([eq(PLUS, 3), eq(MINUS, 1)], "xy"), "too-large")

    def test_a_number_not_told_from_0_refuses_the_whole(self):
        rows = [eq('["mul",["add",["constant","pi"],["ln",2]],"x"]', 1), eq(Y, 1)]
        self.assertEqual(asked(rows), [("", "(1/(ln(2) + pi)), 1")])
        with patch.attribute(decide, "is_zero", lambda _: None):
            self.assertEqual(asked(rows), "could-not-do-this")

    def test_the_unknowns_are_given_in_the_order_they_were_asked_and_the_free_numbers_in_the_order_they_are_used(self):
        rows = [eq(total(X, Y, Z), 6), eq(MINUS, 2)]
        self.assertEqual(asked(rows, "xyz"), [("", "(4 + ((-1·t1)/2)), (2 + ((-1·t1)/2)), t1")])
        self.assertEqual(asked(rows, "zxy"), [("", "(4 + (-2·t1)), (t1 + 2), t1")])
        # What stands alone is given by the rest: y = 2x + 3 is not x = (y − 3)/2.
        self.assertEqual(asked([eq(Y, total(term(2, "x"), "3"))]), [("", "t1, ((2·t1) + 3)")])

    def test_the_size_of_the_work_and_not_how_many_unknowns_there_are_is_what_is_too_large(self):
        names = "pqrsuvwxyzk"
        chain = [eq(total('"%s"' % one, '"%s"' % other), 1) for one, other in zip(names, names[1:])]
        self.assertEqual(asked(chain, names), [("", ", ".join(["t1", "(1 + (-1·t1))"] * 5 + ["t1"]))])
        with patch.attribute(linear, "MOST_WORK", 1_000):
            self.assertEqual(asked(chain, names), "too-large")
        # Those that share no unknown are worked apart.
        self.assertEqual(asked([eq('"%s"' % name, 1) for name in names], names), [("", ", ".join("1" * 11))])

    def test_ten_equations_in_ten_unknowns_are_stopped_wherever_they_have_come_to(self):
        # How soon a cancel stops them is held in the engine itself (LinearSystemTests.swift).
        for after in (5_000, 100_000, 1_000_000):
            with self.subTest(after):
                self.assertTrue(stopped(request(LONG, "pqrsuvwxyz"), after))
                state.restore()
                self.assertEqual(asked([eq(PLUS, 3), eq(MINUS, 1)]), [("", "2, 1")])

    def test_each_place_is_worked_from_the_equations_as_they_were_read(self):
        # Where a is 0 the equations are worked again with 0 in them, and nothing divided by a on the way is used.
        seen, own = [], linear.Worked.__init__

        def recorded(self, kinds, rows, order):
            own(self, kinds, rows, order)
            seen.append(len(self.pivots))
        with patch.attribute(linear.Worked, "__init__", recorded):
            asked([eq(total(term(A, "x"), term(1, "y")), 1), eq(total(X, term(A, "y")), 1)])
        self.assertEqual(seen, [2, 1, 1])


if __name__ == "__main__":
    unittest.main()
