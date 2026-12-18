"""Tests for install.py, using a temporary home and project folder."""
from contextlib import redirect_stdout
import io
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import install  # noqa: E402


def run(*args):
    out = io.StringIO()
    with redirect_stdout(out):
        code = install.main(list(args))
    return code, out.getvalue()


class InstallTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def skill(self, folder):
        return self.home / folder / "last-playable"

    def test_default_installs_for_claude_code(self):
        code, out = run("--home", str(self.home))
        self.assertEqual(code, 0, out)
        for f in install.FILES:
            self.assertTrue((self.skill(".claude/skills") / f).is_file(), f)
        self.assertFalse(self.skill(".agents/skills").exists())
        self.assertIn("claude: installed", out)

    def test_both_agents_and_rerun_is_unchanged(self):
        run("--home", str(self.home), "--agent", "both")
        code, out = run("--home", str(self.home), "--agent", "both")
        self.assertEqual(code, 0)
        self.assertIn("claude: unchanged", out)
        self.assertIn("codex: unchanged", out)

    def test_project_install(self):
        project = self.home / "my-obby"
        project.mkdir()
        code, out = run("--project", str(project), "--agent", "codex")
        self.assertEqual(code, 0, out)
        self.assertTrue((project / ".agents/skills/last-playable/SKILL.md").is_file())

    def test_missing_project_folder_is_an_error(self):
        code, _ = run("--project", str(self.home / "nope"))
        self.assertEqual(code, 2)

    def test_old_copy_is_updated(self):
        run("--home", str(self.home))
        (self.skill(".claude/skills") / "scripts/last_playable.luau").write_text("old", encoding="utf-8")
        code, out = run("--home", str(self.home))
        self.assertEqual(code, 0)
        self.assertIn("claude: updated", out)
        self.assertNotEqual((self.skill(".claude/skills") / "scripts/last_playable.luau").read_text(), "old")

    def test_never_overwrites_someone_elses_skill(self):
        other = self.skill(".claude/skills")
        other.mkdir(parents=True)
        (other / "SKILL.md").write_text("---\nname: something-else\n---\n", encoding="utf-8")
        code, out = run("--home", str(self.home))
        self.assertEqual(code, 1)
        self.assertIn("skipped", out)
        self.assertIn("something-else", (other / "SKILL.md").read_text())
        code, _ = run("--home", str(self.home), "--uninstall")
        self.assertTrue(other.exists())
        code, _ = run("--home", str(self.home), "--force")
        self.assertEqual(code, 0)
        self.assertTrue(install.is_ours(other))

    def test_uninstall(self):
        run("--home", str(self.home), "--agent", "both")
        code, out = run("--home", str(self.home), "--agent", "both", "--uninstall")
        self.assertEqual(code, 0)
        self.assertFalse(self.skill(".claude/skills").exists())
        self.assertFalse(self.skill(".agents/skills").exists())
        self.assertIn("codex: removed", out)

    def test_update_leaves_local_additions_untouched(self):
        run("--home", str(self.home))
        dest = self.skill(".claude/skills")
        script = dest / "scripts/last_playable.luau"
        script.write_text("older release", encoding="utf-8")
        note = dest / "scripts/my-playtest-notes.txt"
        note.write_text("keep my notes", encoding="utf-8")

        code, out = run("--home", str(self.home))

        self.assertEqual(code, 1, out)
        self.assertEqual(note.read_text(encoding="utf-8"), "keep my notes")
        self.assertEqual(script.read_text(encoding="utf-8"), "older release")

    def test_uninstall_leaves_local_additions_untouched(self):
        run("--home", str(self.home))
        dest = self.skill(".claude/skills")
        note = dest / "playtest-notes.txt"
        note.write_text("keep my notes", encoding="utf-8")

        code, out = run("--home", str(self.home), "--uninstall")

        self.assertEqual(code, 1, out)
        self.assertEqual(note.read_text(encoding="utf-8"), "keep my notes")
        self.assertTrue((dest / "SKILL.md").is_file())

    def test_installed_skill_still_produces_a_chunk(self):
        run("--home", str(self.home))
        scripts = self.skill(".claude/skills") / "scripts"
        sys.path.insert(0, str(scripts))
        try:
            import importlib.util
            spec = importlib.util.spec_from_file_location("installed_command", scripts / "command.py")
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            self.assertIn('LastPlayable.run(game, "save", "x")', mod.chunk("save", "x"))
        finally:
            sys.path.remove(str(scripts))


if __name__ == "__main__":
    unittest.main()
