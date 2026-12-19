import unittest

from session_timing import analyze

SAMPLE = """LIFE-PHASE round=1 start=50.00 setup=1.0 pair=2.0 policy=1.0 draft=0.0 export=0.0 cleanup=1.0 total=5.0
LIFE round=1 t=0.01 turns=3 undo=1 footprintMB=12.0 descriptors=8 p50=5.00ms max=5.00ms
LIFE-PHASE round=2 start=51.00 setup=1.0 pair=1.0 policy=1.0 draft=0.0 export=0.0 cleanup=1.0 total=4.0
LIFE round=2 t=1.00 turns=6 undo=1 footprintMB=13.0 descriptors=9 p50=4.00ms max=4.00ms
LIFE-PHASE round=3 start=52.00 setup=1.0 pair=1.0 policy=2.0 draft=1200.0 export=0.0 cleanup=1.0 total=1205.0
LIFE completed rooms=3 turns=9 undo=1
✔ Test keepOneCoordinatorAliveAcrossRooms() passed after 4.125 seconds.
"""


class SessionTimingTests(unittest.TestCase):
    def test_tail_after_last_batch_is_counted(self):
        result = analyze(SAMPLE, 4)
        self.assertEqual(result["ms"]["total"]["median"], 5)
        self.assertEqual(result["ms"]["total"]["p95"], 1205)
        self.assertEqual(result["ms"]["draft"]["over1s"], 1)
        self.assertEqual(result["slowestPhase"], "draft")
        self.assertEqual(result["slowestRoom"], 3)
        self.assertEqual(result["samples"], 2)

    def test_final_sample_can_include_partial_batch(self):
        sample = "LIFE round=3 t=3.21 turns=9 undo=1 footprintMB=14.0 descriptors=9 p50=1205.00ms max=1205.00ms"
        self.assertEqual(analyze(SAMPLE.replace("LIFE completed", sample + "\nLIFE completed"))["samples"], 3)

    def test_rejects_incomplete_or_inconsistent_evidence(self):
        for before, after in [("✔ Test", "➜ Test"), ("rooms=3", "rooms=2"), ("turns=9", "turns=8"),
                              ("undo=1", "undo=2"), ("round=3", "round=2"), ("start=51", "start=49"),
                              ("draft=1200", "draft=1"), ("max=5", "max=8"), ("p50=4", "p50=0"),
                              ("t=1.00", "t=0.00"), ("descriptors=8", "descriptors=0"),
                              ("footprintMB=13", "footprintMB=0"), ("LIFE round=2", "ignored")]:
            with self.subTest(before=before), self.assertRaises(ValueError):
                analyze(SAMPLE.replace(before, after))
        for text in ["", SAMPLE + "✘ Test failed", SAMPLE + SAMPLE, SAMPLE + "LIFE-PHASE"]:
            with self.assertRaises(ValueError):
                analyze(text)

    def test_rejects_disagreement_between_clocks(self):
        for before, after in [("t=1.00", "t=1.20"), ("start=52", "start=72"),
                              ("4.125 seconds", "3.025 seconds")]:
            with self.subTest(before=before), self.assertRaises(ValueError):
                analyze(SAMPLE.replace(before, after))

    def test_rejects_short_runs_and_invalid_duration(self):
        for seconds in (5, -1, float("inf"), float("nan")):
            with self.assertRaises(ValueError):
                analyze(SAMPLE, seconds)


if __name__ == "__main__":
    unittest.main()
