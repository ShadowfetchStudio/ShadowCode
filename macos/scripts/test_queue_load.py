from contextlib import redirect_stdout
import io
from pathlib import Path
from unittest.mock import patch
import runpy
import unittest

queue = runpy.run_path(str(Path(__file__).with_name("queue-load.py")))
summarize = queue["summarize"]


class PressureControls(unittest.TestCase):
    def test_declines_added_load_on_a_busy_host(self):
        with patch("os.getloadavg", return_value=(23, 0, 0)), self.assertRaisesRegex(RuntimeError, "already high"):
            with queue["pressure"](None):
                self.fail("Test started on an overloaded host")

    def test_failed_trial_releases_every_worker(self):
        stopped = []

        def worker(stop, *_):
            stopped.append(stop.wait(timeout=5))
            return 1

        with patch("os.getloadavg", return_value=(1, 0, 0)), patch.dict(
                queue["pressure"].__wrapped__.__globals__, compress=worker, write_ring=worker):
            with self.assertRaisesRegex(RuntimeError, "interrupted"):
                with queue["pressure"](None):
                    raise RuntimeError("interrupted")
        self.assertEqual(stopped, [True] * 4)


class QueueTraceChecks(unittest.TestCase):
    def setUp(self):
        self.log = "".join(
            f"QUEUE-FILL round={r} size={n} ms={r}.0 reloads=2 slowestMs={r}.0 "
            f"over50ms=0 at=[] p99Ms=0.5 history=10000\n"
            for r in range(1, 21) for n in (230, 500)
        )

    def test_counts_and_nearest_rank(self):
        out = io.StringIO()
        with redirect_stdout(out):
            summarize(self.log, 20, 10000)
        rows = out.getvalue().splitlines()
        self.assertEqual(len(rows), 2)
        self.assertIn("sends=4600", rows[0])
        self.assertIn("sends=10000", rows[1])
        for line in rows:
            self.assertIn("batchMedianMs=10.50 batchP95Ms=19.00", line)

    def test_does_not_score_an_incomplete_or_mixed_run(self):
        for name, log in [
            ("skipped", "Test skipped"),
            ("partial", self.log[:-7]),
            ("duplicate", self.log + self.log),
            ("missing", self.log.split("\n", 1)[1]),
            ("wrong history", self.log.replace("history=10000", "history=0", 1)),
            ("duplicate key", self.log.replace("ms=1.0", "ms=99 ms=1.0", 1)),
            ("malformed", self.log.replace("ms=1.0", "ms=1.0x", 1)),
            ("impossible rank", self.log.replace("p99Ms=0.5", "p99Ms=10", 1)),
            ("impossible count", self.log.replace("over50ms=0", "over50ms=501", 1)),
            ("no reader count", self.log.replace("reloads=2", "", 1)),
            ("mixed size", self.log.replace("size=500", "size=30", 1)),
        ]:
            with self.subTest(name=name), self.assertRaises(ValueError):
                summarize(log, 20, 10000)


if __name__ == "__main__":
    unittest.main()
