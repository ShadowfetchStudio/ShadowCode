"""Exercise the independent SC-138 completion guard with synthetic records only."""
import json
import unittest

from verify_tests import check_parameters, planned, verify

SUITE = "ShadowCodeAppTests.Panels"
NAME = SUITE + "/opens()"
RAW = NAME + "/Panels.swift:7:2"
LOG = """◇ Test run started.
◇ Suite Panels started.
◇ Test opens() started.
✔ Test opens() passed after 0.001 seconds.
✔ Suite Panels passed after 0.001 seconds.
✔ Test run with 1 test in 1 suite passed after 0.001 seconds.
App test runner exit on worker
0   ShadowCodeAppTests  0x0000000000000123 appTestScratch + 8
1   libsystem_c.dylib   0x0000000000000124 exit + 20
2   Testing             0x0000000000000125 swiftTestMain + 8
"""


def event(kind, identity=None, count=1, suites=1):
    payload = dict(kind=kind)
    if identity:
        payload["testID"] = identity
    if kind == "runEnded":
        payload["messages"] = [dict(symbol="pass",
                                    text=f"Test run with {count} tests in {suites} suites passed after 0.001 seconds.")]
    return dict(kind="event", payload=payload)


def declaration(kind, identity):
    return dict(kind="test", payload=dict(kind=kind, id=identity))


class CompletionTests(unittest.TestCase):
    def setUp(self):
        self.flow = [declaration("suite", SUITE), declaration("function", RAW),
                     event("runStarted"), event("testStarted", SUITE),
                     event("testStarted", RAW), event("testEnded", RAW),
                     event("testEnded", SUITE), event("runEnded")]

    def result(self, log=LOG, expected=None):
        return verify(expected or {NAME}, map(json.dumps, self.flow), log, require_exit=True)

    def test_complete(self):
        self.assertEqual(self.result(), (1, 0))

    def test_departure_on_main_or_no_trace(self):
        for log in (LOG.replace("worker", "main"), LOG[:LOG.index("App test runner")]):
            with self.assertRaises(ValueError):
                self.result(log)

    def test_status_zero_early_exit(self):
        for end in range(len(self.flow)):
            with self.subTest(end=end):
                with self.assertRaises(ValueError):
                    verify({NAME}, map(json.dumps, self.flow[:end]), LOG)

    def test_complete_subset_is_not_the_whole_plan(self):
        with self.assertRaises(ValueError):
            self.result(expected={NAME, SUITE + "/alsoOpens()"})

    def test_different_suite_cannot_fulfil_a_planned_method(self):
        with self.assertRaises(ValueError):
            self.result(expected={"ShadowCodeAppTests.Others/opens()"})

    def test_incomplete_or_duplicate_function(self):
        self.flow.insert(5, event("testEnded", RAW))
        with self.assertRaises(ValueError):
            self.result()
        del self.flow[5:7]
        with self.assertRaises(ValueError):
            self.result()

    def test_missing_parameter(self):
        self.flow.insert(5, event("testCaseStarted", RAW))
        with self.assertRaises(ValueError):
            self.result()

    def test_missing_or_wrong_printed_summary(self):
        for log in (LOG.split("✔ Test run")[0], LOG.replace("1 test", "2 tests"), LOG + "◇ Test run started.\n"):
            with self.assertRaises(ValueError):
                self.result(log)

    def test_skip_and_opt_in(self):
        other = SUITE + "/optional()"
        skip_id = other + "/Panels.swift:10:2"
        self.flow[5:5] = [declaration("function", skip_id), event("testSkipped", skip_id)]
        plan = {NAME, other}
        self.flow[-1] = event("runEnded", count=2)
        log = LOG.replace("1 test", "2 tests").replace("✔ Suite", "➜ Test optional() skipped.\n✔ Suite")
        self.assertEqual(verify(plan, map(json.dumps, self.flow), log, allowed_skips={other}), (1, 1))
        with self.assertRaises(ValueError):
            self.result(log, plan)
        with self.assertRaises(ValueError):
            verify(plan, map(json.dumps, self.flow), log, allowed_skips={other}, require_execution=True)

    def test_a_header_is_not_a_caller_record(self):
        text, stack = LOG.split("App test runner exit")
        header = "App test runner exit"
        for damaged in (text + header + " on worker\n", header + stack + text,
                        LOG + header + " on main\n", LOG.replace("exit + 20", "cleanup + 20"),
                        LOG.replace("1   libsystem_c", "3   libsystem_c")):
            with self.subTest(log=damaged), self.assertRaises(ValueError):
                self.result(damaged)

    def test_machine_and_printed_summaries_must_agree(self):
        self.flow[-1] = event("runEnded", count=2)
        with self.assertRaises(ValueError):
            self.result()
        self.flow[-1] = event("runEnded")
        self.flow[5]["payload"]["messages"] = [{"symbol": "fail", "text": "Failed"}]
        with self.assertRaises(ValueError):
            self.result()

    def test_a_summary_does_not_replace_the_methods(self):
        for log in (LOG.replace("Panels", "Other"),
                    "\n".join(line for line in LOG.splitlines() if "opens()" not in line)):
            with self.assertRaises(ValueError):
                self.result(log)
        del self.flow[6]
        del self.flow[3]
        with self.assertRaises(ValueError):
            self.result()

    def test_older_runner_omits_suite_count_but_still_needs_suite_boundaries(self):
        # macOS 15 prints "Test run with N tests passed ...". Look for the suite IDs in both records.
        self.flow[-1]["payload"]["messages"][0]["text"] = "Test run with 1 test passed after 0.001 seconds."
        log = LOG.replace(" in 1 suite", "")
        self.assertEqual(self.result(log), (1, 0))
        with self.assertRaises(ValueError):
            self.result(LOG.replace(" in 1 suite", " in 2 suites"))
        del self.flow[6]
        del self.flow[3]
        with self.assertRaises(ValueError):
            self.result(log)

    def test_an_empty_other_target_is_permitted(self):
        self.flow.extend([event("runStarted"), event("runEnded", count=0, suites=0)])
        self.assertEqual(self.result(), (1, 0))
        self.flow.pop()
        with self.assertRaises(ValueError):
            self.result()

    def test_disabled_suite_and_its_methods_are_recorded(self):
        name = "ShadowCodeAppTests.SnapshotTests/mainInterfacesInLightAndDark()"
        sid = "ShadowCodeAppTests.SnapshotTests"
        raw = name + "/SnapshotTests.swift:92:6"
        self.flow[:0] = [declaration("suite", sid), declaration("function", raw)]
        self.flow[-1:] = [event("testSkipped", sid), event("testSkipped", raw),
                          event("runEnded", count=2, suites=2)]
        log = LOG.replace("✔ Test run with 1 test in 1 suite", "➜ Suite SnapshotTests skipped.\n"
                          "➜ Test mainInterfacesInLightAndDark() skipped.\n✔ Test run with 2 tests in 2 suites")
        self.assertEqual(self.result(log, {NAME, name}), (1, 1))
        del self.flow[-3]
        with self.assertRaises(ValueError):
            self.result(log, {NAME, name})

    def test_parameter_case_pairs_cannot_be_lost_together(self):
        self.flow[1]["payload"]["isParameterized"] = True
        self.flow[5]["payload"]["messages"] = [dict(symbol="pass", text="Test opens() with 2 test cases passed after 0.001 seconds.")]
        log = LOG.replace("opens() passed", "opens() with 2 test cases passed")
        with self.assertRaises(ValueError):
            self.result(log)
        lines = []
        for index, value in enumerate(("false", "true\r\nthird line")):
            message = f"Test case passing 1 argument flag → {value} to opens() started."
            lines.append("◇ " + message)
            start = event("testCaseStarted", RAW)
            finish = event("testCaseEnded", RAW)
            start["payload"].update(instant={"absolute": index * 2}, iteration=1,
                                    messages=[dict(symbol="default", text=message)])
            finish["payload"].update(instant={"absolute": index * 2 + 1}, iteration=1)
            self.flow[5+index*2:5+index*2] = [start, finish]
        log = log.replace("✔ Test opens()", "\n".join(lines) + "\n✔ Test opens()")
        self.assertEqual(self.result(log), (1, 0))
        for changed in (log.replace("2 test cases", "1 test case"),
                        log.replace(lines[1], ""), log.replace(lines[1], lines[0])):
            with self.assertRaises(ValueError):
                self.result(changed)
        self.flow[8]["payload"]["instant"]["absolute"] = 1.5
        with self.assertRaisesRegex(ValueError, "unmatched parameter"):
            self.result(log)
        self.flow[8] = self.flow[6]
        with self.assertRaisesRegex(ValueError, "replayed parameter"):
            self.result(log)

    def test_approval_cases_are_required_even_when_both_records_agree(self):
        method = "aChangedFileAsksAndReturnLeavesItWaiting(inbox:way:)"
        name = "ShadowCodeAppTests.ApprovalWarningTests/" + method
        cases = []
        lines = []
        for inbox in ("true", "false"):
            for way in ("click", "key", "reviewSheet"):
                text = f"Test case passing 2 arguments inbox → {inbox}, way → .{way} to {method} started."
                lines.append("◇ " + text)
                cases.append((name, dict(kind="testCaseStarted", instant=dict(absolute=len(cases)),
                                         messages=[dict(symbol="default", text=text)])))
                cases.append((name, dict(kind="testCaseEnded", instant=dict(absolute=len(cases)))))
        check_parameters(cases, "\n".join(lines), {name})
        with self.assertRaisesRegex(ValueError, "approval"):
            check_parameters(cases[:-2], "\n".join(lines[:-1]), {name})
        with self.assertRaisesRegex(ValueError, "approval"):
            check_parameters([], "", {name})
        cases[-2][1]["messages"] = cases[0][1]["messages"]
        lines[-1] = lines[0]
        with self.assertRaisesRegex(ValueError, "approval"):
            check_parameters(cases, "\n".join(lines), {name})

    def test_new_target_not_lost(self):
        discovery = NAME + "\nNewTests.Group/opens()\nNewTests.closes()\n"
        self.assertEqual(planned(discovery, "app"), {NAME})
        self.assertEqual(planned(discovery, "core"), {"NewTests.Group/opens()", "NewTests/closes()"})
        self.assertEqual(planned(discovery, "core", "opens"), {"NewTests.Group/opens()"})
        with self.assertRaises(ValueError):
            planned(discovery, "core", "removed")
        with self.assertRaises(ValueError):
            planned(discovery + NAME, "app")


if __name__ == "__main__":
    unittest.main(verbosity=2)
