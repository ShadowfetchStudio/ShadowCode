"""Regression checks for the project learning loop. No network or app data."""
import json
import re
import unittest
import tempfile
from pathlib import Path

from loop import HERE, append_round, draft, compare, plan, validate


class LearningTests(unittest.TestCase):
    def setUp(self):
        self.rows = [json.loads(line) for line in (HERE / "experiments.jsonl").read_text().splitlines()]
        self.row = self.rows[-1] | dict(status="blocked", value=10, direction="lower")

    def test_draft_does_not_carry_forward_claims(self):
        rows = draft(validate(self.rows), "abc1234")
        self.assertTrue(all(r["status"] == "pending" and r["value"] is None and not r["lesson"] for r in rows))

    def test_import_preserves_history_and_rejects_stale_or_partial_data(self):
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "observations.jsonl"
            first = (HERE / "experiments.jsonl").read_text()
            log.write_text(first)
            new = [r | dict(lesson="new test", evidence=self.row["evidence"])
                   for r in draft(validate(self.rows), "abc1234")]
            with self.assertRaises(ValueError):
                append_round(log, first, new[:-1])
            self.assertEqual(log.read_text(), first)
            append_round(log, first, new)
            self.assertTrue(log.read_text().startswith(first))
            with self.assertRaises(ValueError):
                append_round(log, first, new)

    def test_explicit_round_is_forward_only_and_must_match_the_import(self):
        history = validate(self.rows)
        last = self.rows[-1]["round"]
        for number in (last, last - 1, 0, True, last + 0.5):
            with self.subTest(number=number), self.assertRaises(ValueError):
                draft(history, "abc1234", round_number=number)
        number = last + 3
        new = [row | dict(lesson="retested", evidence=self.row["evidence"])
               for row in draft(history, "abc1234", round_number=number)]
        self.assertEqual({r["round"] for r in new}, {number})
        self.assertEqual(len(new), len(history))
        self.assertTrue(all(r["status"] == "pending" and r["value"] is None for r in new))
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "observations.jsonl"
            original = (HERE / "experiments.jsonl").read_text()
            log.write_text(original)
            # The default remains strictly consecutive. An explicit number
            # cannot omit cases or change any imported record's round.
            for records, target in ((new, None), (new, number + 1), (new[:-1], number),
                                    (new + [new[0]], number), (new, last)):
                with self.subTest(target=target), self.assertRaises(ValueError):
                    append_round(log, original, records, round_number=target)
                self.assertEqual(log.read_text(), original)
            append_round(log, original, new, round_number=number)
            saved = log.read_text()
            self.assertTrue(saved.startswith(original))
            updated = validate([json.loads(line) for line in saved.splitlines()])
            self.assertEqual({r["round"] for r in draft(updated, "abc1234")}, {number + 1})
            with self.assertRaises(ValueError):
                append_round(log, original, new, round_number=number)
            self.assertEqual(log.read_text(), saved)

    def test_all_passes(self):
        self.assertGreaterEqual(len(validate(self.rows)), 5)

    def test_invalid_values(self):
        for value in (float("nan"), float("inf"), -1, True, None):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate(self.rows[:-1] + [self.row | dict(status="passed", value=value)])

    def test_missing_or_external_evidence(self):
        for evidence in ("missing.md", "../README.md"):
            with self.assertRaises(ValueError):
                validate(self.rows[:-1] + [self.row | dict(evidence=evidence)])

    def test_repeated_case(self):
        with self.assertRaises(ValueError):
            validate(self.rows + [self.rows[-1]])

    def test_no_comparison_across_conditions(self):
        for key in ("unit", "metric", "fixture", "direction"):
            self.assertIsNone(compare([self.row, self.row | {key: "different"}]))
        self.assertIsNone(compare([self.row, self.row | dict(value=None)]))

    def test_blocker_survives_new_fixture(self):
        other = self.row | dict(round=self.row["round"] + 1, fixture="unrelated", status="passed", value=0)
        self.assertEqual(plan({"case": [self.row, other]})[0][0], 0)

    def test_multiple_fixtures_need_independent_repairs(self):
        other = self.row | dict(round=10, fixture="second fixture")
        fixed = other | dict(round=11, status="passed", value=0)
        series = [self.row, other, fixed]
        self.assertEqual(plan({"case": series})[0][0], 0)
        series.append(self.row | dict(round=12, status="passed", value=0))
        self.assertEqual(plan({"case": series})[0][0], 4)

    def test_unmeasured_blocker_needs_a_measured_pass(self):
        unknown = self.row | dict(value=None)
        pending = unknown | dict(round=10, status="pending")
        self.assertEqual(plan({"case": [unknown, pending]})[0][0], 0)
        fixed = pending | dict(round=11, status="passed", value=0)
        self.assertEqual(plan({"case": [unknown, pending, fixed]})[0][0], 4)

    def test_matched_repair_and_recurrence(self):
        fixed = self.row | dict(round=self.row["round"] + 1, status="passed", value=0)
        self.assertEqual(plan({"case": [self.row, fixed]})[0][0], 4)
        for direction, value in (("higher", 9), ("lower", 11)):
            before = fixed | dict(direction=direction, value=10)
            after = before | dict(round=before["round"] + 1, value=value)
            self.assertEqual(plan({"case": [before, after]})[0][0], 1)


class KeychainRuleTests(unittest.TestCase):
    """The notes are instructions to the next agent. None of them may send it to the Keychain.

    A temporary home folder does not move the Keychain, so a keychain command run "for a
    test" changes the owner's own list (review finding SC-084).
    """

    RULE = "Never run the `security` command for a test or a UI run"
    NOTICE = "Must not be repeated"
    # `security` subcommands that make, open, reorder or read a keychain.
    COMMAND = re.compile(r"\b(?:create|delete|unlock|lock|list|default|login)-keychains?\b"
                         r"|\bset-keychain-settings\b"
                         r"|\bsecurity\s+(?:add|find|delete|import|export|set|show|dump)-[a-z-]+")
    # How the history describes a keychain made for one run.
    OLD_METHOD = re.compile(r"isolated (?:data and |HOME/data/)?[Kk]eychain|scratch test keychain")
    # The withdrawn script that made it.
    OLD_SCRIPT = "`ui/ctl.sh"

    def notes(self):
        paths = [*sorted(HERE.glob("*.md")), HERE.parent / "docs" / "MAC_PARITY.md"]
        return {path.name: path.read_text().splitlines() for path in paths}

    def test_the_rule_says_what_to_use_instead(self):
        lessons = " ".join((HERE / "LEARNINGS.md").read_text().split())
        self.assertEqual(lessons.count(self.RULE), 1)
        rule = lessons[lessons.index(self.RULE):][:700]
        for words in ("in-memory store", "MemorySecretStore", "SHADOWCODE_ROOM_PROBE=1"):
            self.assertIn(words, rule)

    def test_the_instructions_name_no_keychain_command(self):
        notes = self.notes()
        for name in ("LEARNINGS.md", "SESSION_HANDOFF.md", "LEARNING_LOOP.md"):
            found = [f"{name}:{number}" for number, line in enumerate(notes[name], 1) if self.COMMAND.search(line)]
            self.assertEqual(found, [])
        handoff = " ".join(" ".join(notes["SESSION_HANDOFF.md"]).split())
        self.assertNotIn("with its own keychain", handoff)
        self.assertIn(self.RULE, handoff)

    def test_history_marks_the_old_method(self):
        described = 0
        for name, lines in self.notes().items():
            for index, line in enumerate(lines):
                if not (self.COMMAND.search(line) or self.OLD_METHOD.search(line) or self.OLD_SCRIPT in line):
                    continue
                described += 1
                # The notice is on that line, just before it or up to four lines after it.
                with self.subTest(place=f"{name}:{index + 1}"):
                    self.assertTrue(any(self.NOTICE in later for later in lines[max(0, index - 2):index + 5]),
                                    "describes the old keychain method without saying it must not be repeated")
        self.assertGreaterEqual(described, 8)


if __name__ == "__main__":
    unittest.main()
