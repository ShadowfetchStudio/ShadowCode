"""Check both sides of the transcript pipeline without starting an application."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


class PipelineTests(unittest.TestCase):
    def test_runner_status_has_priority_when_both_fail(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            tee = root / "tee"
            tee.write_text("#!/bin/bash\ncat >/dev/null\nexit 74\n")
            tee.chmod(0o700)
            for runner, bad_log in [(0, False), (0, True), (37, False), (37, True)]:
                with self.subTest(runner=runner, broken_tee=bad_log):
                    log = root / f"log-{runner}-{bad_log}"
                    env = dict(os.environ)
                    env["PATH"] = (str(root) + ":" if bad_log else "") + "/usr/bin:/bin"
                    script = Path(__file__).with_name("test-log.sh")
                    receipt = subprocess.run(["bash", str(script), str(log), "/bin/sh", "-c",
                                              f"echo start; echo finish >&2; exit {runner}"],
                                             env=env, capture_output=True, text=True, timeout=10)
                    self.assertEqual(receipt.returncode, runner or (74 if bad_log else 0))
                    self.assertIn(f"Test process status {runner}, log status {74 if bad_log else 0}", receipt.stderr)
                    if not bad_log:
                        self.assertEqual(log.read_text(), "start\nfinish\n")
                        self.assertEqual(receipt.stdout, log.read_text())


if __name__ == "__main__":
    unittest.main()
