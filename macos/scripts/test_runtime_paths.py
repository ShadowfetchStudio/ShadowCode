"""Use a synthetic Mach-O executable. No installed program is ever changed."""
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import runtime_paths


class RuntimePathsTests(unittest.TestCase):
    def test_preserves_valid_search_paths_and_dependencies(self):
        with tempfile.TemporaryDirectory() as work:
            directory = Path(work)
            program = directory / "Fixture"
            outside = str(directory / "A build folder")
            subprocess.run(["xcrun", "clang", "-x", "c", "-", "-Wl,-rpath," + outside,
                            "-Wl,-rpath,@loader_path", "-Wl,-rpath,/usr/lib/swift", "-o", str(program)],
                           check=True, input=b"int main(void) { return 0; }")
            paths, dependencies = runtime_paths.commands(program)
            self.assertIn(outside, paths)
            with self.assertRaisesRegex(ValueError, "build-machine"):
                runtime_paths.check(program)
            runtime_paths.check(program, remove=True)
            runtime_paths.check(program)
            after = program.read_bytes()
            runtime_paths.check(program, remove=True)
            self.assertEqual(program.read_bytes(), after)
            self.assertEqual(runtime_paths.commands(program), ([p for p in paths if p != outside], dependencies))
            self.assertIn("@loader_path", runtime_paths.commands(program)[0])
            self.assertIn("/usr/lib/swift", runtime_paths.commands(program)[0])
            subprocess.run(["codesign", "--force", "--sign", "-", str(program)], capture_output=True, check=True)
            subprocess.run(["codesign", "--verify", "--strict", str(program)], capture_output=True, check=True)
            subprocess.run([str(program)], check=True)

    def test_does_not_edit_unknown_dependencies_or_links(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "Copy"
            path.write_bytes(b"fixture")
            alias = path.with_name("Alias")
            alias.symlink_to(path)
            with self.assertRaisesRegex(ValueError, "ordinary"):
                runtime_paths.check(alias, remove=True)
            with patch.object(runtime_paths, "commands", return_value=(["/build path"], ["@rpath/Example.dylib"])):
                with self.assertRaisesRegex(ValueError, "non-system"):
                    runtime_paths.check(path, remove=True)
            self.assertEqual(path.read_bytes(), b"fixture")


if __name__ == "__main__":
    unittest.main()
