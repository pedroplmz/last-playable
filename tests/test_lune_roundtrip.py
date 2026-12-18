"""Run last-playable inside Lune, whose Roblox instance model (rbx-dom) reads and writes real
place files. Needs `lune` on PATH (or LUNE=/path/to/lune); CI installs a pinned, checksummed
Lune 0.11.2. Without Lune the test is skipped with a reason.

Lune is still not Roblox Studio: for example its Clone() copies instances whose Archivable is
false, and it has no Terrain voxels. See eval/README.md.
"""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "skills" / "last-playable" / "scripts"))
import command  # noqa: E402

LUNE = os.environ.get("LUNE") or shutil.which("lune")
CHUNKS = {"save": ("save", "lune roundtrip"), "mark": ("mark", None), "diff": ("diff", None),
          "restore": ("restore", None), "restore-bad": ("restore", "cp-9999"),
          "list": ("list", None)}


@unittest.skipIf(LUNE is None, "lune is not installed; set LUNE or put lune on PATH")
class LuneRoundTripTest(unittest.TestCase):
    def test_roundtrip_in_lune(self):
        with tempfile.TemporaryDirectory() as tmp:
            for name, (cmd, arg) in CHUNKS.items():
                Path(tmp, name + ".luau").write_text(command.chunk(cmd, arg), encoding="utf-8")
            run = subprocess.run([LUNE, "run", str(HERE / "lune" / "roundtrip.luau"), tmp],
                                 capture_output=True, encoding="utf-8", errors="replace",
                                 timeout=120)
        report = run.stdout + run.stderr
        self.assertEqual(run.returncode, 0, report)
        self.assertNotIn("FAIL", report)
        self.assertGreaterEqual(report.count("PASS"), 10, report)

    def test_studio_scenario_place_in_lune(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "build.luau").write_text(
                (HERE.parent / "eval" / "scenarios" / "build_test_obby.luau").read_text(encoding="utf-8"),
                encoding="utf-8")
            for name in ("save", "mark", "restore"):
                Path(tmp, name + ".luau").write_text(command.chunk(name, None), encoding="utf-8")
            run = subprocess.run([LUNE, "run", str(HERE / "lune" / "scenario.luau"), tmp],
                                 capture_output=True, encoding="utf-8", errors="replace",
                                 timeout=120)
        report = run.stdout + run.stderr
        self.assertEqual(run.returncode, 0, report)
        self.assertNotIn("FAIL", report)
        self.assertEqual(report.count("PASS"), 8, report)


if __name__ == "__main__":
    unittest.main()
