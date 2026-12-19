"""Tests for the Studio comparison's measuring tools: score.py, and fingerprint.luau in Lune."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
SCENARIOS = HERE.parent / "eval" / "scenarios"
sys.path.insert(0, str(SCENARIOS))
sys.path.insert(0, str(HERE.parent / "skills" / "last-playable" / "scripts"))
import command  # noqa: E402
import score  # noqa: E402

LUNE = os.environ.get("LUNE") or shutil.which("lune")


def fp(items):
    return {"fingerprint": 1, "counts": {}, "items": items}


class DiffTest(unittest.TestCase):
    def test_identical_is_exact(self):
        a = fp({"Workspace.A": ["Part|pos=0"], "ServerScriptService.S": ["Script|src=3:9"]})
        r = score.diff(a, a)
        self.assertTrue(r["exact"])
        self.assertEqual(r["objects_lost"], 0)

    def test_lost_changed_added_and_scripts(self):
        target = fp({"Workspace.A": ["Part|pos=0"], "Workspace.B": ["Part|pos=1"],
                     "ServerScriptService.S": ["Script|src=3:9"]})
        after = fp({"Workspace.A": ["Part|pos=5"], "ServerScriptService.S": ["Script|src=1:1"],
                    "Workspace.New": ["Part|pos=2"]})
        r = score.diff(target, after)
        self.assertFalse(r["exact"])
        self.assertEqual((r["objects_lost"], r["objects_changed"], r["objects_added"]), (1, 2, 1))
        self.assertEqual((r["scripts_lost"], r["scripts_changed"]), (0, 1))

    def test_same_name_siblings_ignore_order(self):
        target = fp({"Workspace.Part": ["Part|pos=0", "Part|pos=1"]})
        after = fp({"Workspace.Part": ["Part|pos=1", "Part|pos=0"]})
        self.assertTrue(score.diff(target, after)["exact"])
        r = score.diff(target, fp({"Workspace.Part": ["Part|pos=1"]}))
        self.assertEqual((r["objects_lost"], r["objects_changed"]), (1, 0))

    def test_load_accepts_output_window_prefix(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp, "f.json")
            p.write_text("12:00:01.123  " + json.dumps(fp({"Workspace.A": ["Part"]})), encoding="utf-8")
            self.assertIn("Workspace.A", score.load(p)["items"])


class SummaryTest(unittest.TestCase):
    def test_summary_groups_by_arm_and_scenario(self):
        rows = [
            {"arm": "C", "scenario": "S1", "recovered": "yes", "recover_seconds": "30",
             "objects_lost": "0", "objects_changed": "0", "scripts_lost": "0",
             "scripts_changed": "0", "verify_playtest": "pass", "interventions": "0"},
            {"arm": "A", "scenario": "S1", "recovered": "no", "recover_seconds": "900",
             "objects_lost": "40", "objects_changed": "", "scripts_lost": "3",
             "scripts_changed": "", "verify_playtest": "fail", "interventions": "2"},
        ]
        out = score.summary(rows).splitlines()
        self.assertEqual(out[1], "A S1 1 0/1 900.0 40.0 3.0 0/1 2.0")
        self.assertEqual(out[2], "C S1 1 1/1 30.0 0.0 0.0 1/1 0.0")

    def test_template_has_the_columns_summary_reads(self):
        header = (SCENARIOS / "results-template.csv").read_text(encoding="utf-8").splitlines()[0]
        for col in ("arm", "scenario", "recovered", "recover_seconds", "objects_lost",
                    "objects_changed", "scripts_lost", "scripts_changed", "verify_playtest",
                    "interventions", "planned_saves"):
            self.assertIn(col, header.split(","))


@unittest.skipIf(LUNE is None, "lune is not installed; set LUNE or put lune on PATH")
class FingerprintInLuneTest(unittest.TestCase):
    def test_fingerprint_on_scenario_place(self):
        with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryDirectory() as out:
            shutil.copy(SCENARIOS / "build_test_obby.luau", Path(tmp, "build.luau"))
            shutil.copy(SCENARIOS / "fingerprint.luau", Path(tmp, "fingerprint.luau"))
            for name, arg in (("save", None), ("restore", "cp-0001")):
                Path(tmp, name + ".luau").write_text(command.chunk(name, arg), encoding="utf-8")
            run = subprocess.run([LUNE, "run", str(HERE / "lune" / "fingerprint.luau"), tmp, out],
                                 capture_output=True, encoding="utf-8", errors="replace",
                                 timeout=120)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            target = score.load(Path(out, "target.json"))
            saved = score.load(Path(out, "saved.json"))
            broken = score.load(Path(out, "broken.json"))
            restored = score.load(Path(out, "restored.json"))
        self.assertEqual(target["counts"]["stages"], 12)
        self.assertEqual(target["counts"]["coins"], 20)
        self.assertEqual(target["counts"]["checkpoints"], 3)
        self.assertEqual(target["counts"]["scripts"], 4)
        self.assertTrue(any("Part1=Workspace.TestObby.MovingPlatform.Rail" in s
                            for s in target["items"]["Workspace.TestObby.MovingPlatform.RailWeld"]))
        # Arm C's checkpoint store is not counted as work.
        self.assertTrue(score.diff(target, saved)["exact"])
        r = score.diff(target, broken)
        self.assertEqual(r["objects_lost"], 21)  # the Coins folder and its 20 coins
        self.assertEqual((r["scripts_lost"], r["scripts_changed"]), (0, 1))
        # Restoring the checkpoint (in Lune, not Studio) brings back exactly the target.
        self.assertTrue(score.diff(target, restored)["exact"], score.diff(target, restored))


if __name__ == "__main__":
    unittest.main()
