"""Regression tests for last-playable, run against a mock of the Roblox instance API.

The Luau module is executed as Lua 5.1 through lupa (pip install lupa). The exact chunk
that command.py prints for execute_luau is what runs here. Without lupa the suite is
skipped with a reason; .github/workflows/game001.yml installs it so CI always runs it.

    python -m unittest discover -s prototypes/game001/tests
"""
import json
from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
SCRIPTS = HERE.parent / "skills" / "last-playable" / "scripts"
sys.path.insert(0, str(SCRIPTS))
import command  # noqa: E402

try:
    from lupa import lua51
except ImportError:  # pragma: no cover - exercised only where lupa is absent
    lua51 = None

STORE = "LastPlayableCheckpoints"


@unittest.skipIf(lua51 is None, "lupa is not installed: pip install lupa==2.6")
class LastPlayableTest(unittest.TestCase):
    def setUp(self):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        mock_src = (HERE / "mock_roblox.lua").read_text(encoding="utf-8")
        self.mock = self.lua.execute(mock_src)
        g = self.lua.globals()
        g.Instance = self.mock.Instance
        self.game = self.mock.game()
        g.game = self.game
        self.build_game()

    # ---- helpers ----
    def run_cmd(self, name, arg=None):
        out = self.lua.execute(command.chunk(name, arg))
        return json.loads(out)

    def lua_exec(self, code):
        return self.lua.execute(code)

    def build_game(self):
        self.lua_exec("""
            local ws = game:GetService("Workspace")
            local map = Instance.new("Model"); map.Name = "Map"; map.Parent = ws
            for i = 1, 5 do
              local p = Instance.new("Part"); p.Name = "Platform" .. i; p.Parent = map
            end
            local sss = game:GetService("ServerScriptService")
            local s = Instance.new("Script"); s.Name = "RoundManager"
            s.Source = "print('round start')"; s.Parent = sss
            local rs = game:GetService("ReplicatedStorage")
            local m = Instance.new("ModuleScript"); m.Name = "Weapons"
            m.Source = "return {sword = 10}"; m.Parent = rs
            local gui = game:GetService("StarterGui")
            local sg = Instance.new("ScreenGui"); sg.Name = "HUD"; sg.Parent = gui
            local ls = Instance.new("LocalScript"); ls.Name = "HUDController"
            ls.Source = "-- hud"; ls.Parent = sg
        """)

    def dump(self):
        return self.mock.dump(self.game, STORE)

    def wreck(self):
        """What an agent did on stream: 'delete the bad parts of the game'."""
        self.lua_exec("""
            for _, name in ipairs({"Workspace", "ServerScriptService", "ReplicatedStorage", "StarterGui"}) do
              local svc = game:GetService(name)
              for _, c in ipairs(svc:GetChildren()) do
                if c.ClassName ~= "Terrain" and c.ClassName ~= "Camera" then c:Destroy() end
              end
            end
            game:GetService("Workspace").Terrain.Cells = {}
        """)

    # ---- tests ----
    def test_restore_brings_back_a_deleted_game(self):
        before = self.dump()
        self.run_cmd("save", "start")
        self.wreck()
        self.assertNotEqual(self.dump(), before)
        out = self.run_cmd("restore", "cp-0001")
        self.assertEqual(out["restored"], "cp-0001")
        self.assertEqual(self.dump(), before)

    def test_default_restore_picks_last_playable_not_latest(self):
        self.run_cmd("save", "works")
        self.run_cmd("mark")
        playable = self.dump()
        self.lua_exec('game:GetService("ServerScriptService").RoundManager.Source = "error(\'broken\')"')
        self.run_cmd("save", "after AI edit")
        self.wreck()
        out = self.run_cmd("restore")
        self.assertEqual(out["restored"], "cp-0001")
        self.assertTrue(out["playable"])
        self.assertEqual(self.dump(), playable)

    def test_restore_can_be_undone(self):
        self.run_cmd("save", "good")
        self.run_cmd("mark")
        self.lua_exec('local p = Instance.new("Part"); p.Name = "NewBoss"; p.Parent = game:GetService("Workspace")')
        newer = self.dump()
        out = self.run_cmd("restore")
        self.assertNotIn("NewBoss", self.dump())
        self.run_cmd("restore", out["undoWith"])
        self.assertEqual(self.dump(), newer)

    def test_terrain_is_restored(self):
        self.run_cmd("save")
        self.wreck()
        self.assertIn("cells=\n", self.dump() + "\n")
        self.run_cmd("restore", "cp-0001")
        self.assertIn("cells=grass,water", self.dump())

    def test_non_archivable_is_reported_and_left_alone(self):
        self.lua_exec("""
            local p = Instance.new("Part"); p.Name = "RuntimeOnly"; p.Archivable = false
            p.Parent = game:GetService("Workspace")
        """)
        saved = self.run_cmd("save")
        self.assertIn("Workspace.RuntimeOnly", saved["notCopied"])
        self.wreck_except_runtime_only()
        self.run_cmd("restore", "cp-0001")
        self.assertIn("RuntimeOnly", self.dump())
        self.assertIn("Platform3", self.dump())

    def wreck_except_runtime_only(self):
        self.lua_exec("""
            for _, c in ipairs(game:GetService("Workspace"):GetChildren()) do
              if c.Name == "Map" then c:Destroy() end
            end
        """)

    def test_checkpoints_do_not_copy_themselves(self):
        for i in range(3):
            self.run_cmd("save", f"n{i}")
        listing = self.run_cmd("list")["checkpoints"]
        self.assertEqual([c["id"] for c in listing], ["cp-0003", "cp-0002", "cp-0001"])
        nested = self.lua_exec(f"""
            local store = game:GetService("ServerStorage"):FindFirstChild("{STORE}")
            return store:FindFirstChild("cp-0003"):FindFirstChild("ServerStorage"):FindFirstChild("{STORE}")
        """)
        self.assertIsNone(nested)

    def test_saved_scripts_are_counted_and_stored_inert(self):
        saved = self.run_cmd("save")
        self.assertEqual(saved["scripts"], 3)
        dump = self.dump()
        full = self.mock.dump(self.game, "__none__")
        self.assertEqual(dump.count("Script RoundManager"), 1)
        self.assertEqual(full.count("Script RoundManager"), 2)  # live + stored copy
        self.assertIn(f"Folder {STORE}", full)

    def test_diff_shows_what_the_agent_deleted(self):
        self.run_cmd("save")
        self.run_cmd("mark")
        self.wreck()
        d = self.run_cmd("diff")
        self.assertEqual(d["against"], "cp-0001")
        self.assertEqual(d["scriptsThen"], 3)
        self.assertEqual(d["scriptsNow"], 0)
        self.assertGreater(d["instancesThen"], d["instancesNow"])

    def test_pruning_keeps_the_newest_playable(self):
        self.lua_exec("return nil")
        self.run_cmd("save", "the good one")
        self.run_cmd("mark")
        for i in range(22):
            self.run_cmd("save", f"junk {i}")
        ids = [c["id"] for c in self.run_cmd("list")["checkpoints"]]
        self.assertIn("cp-0001", ids)
        self.assertEqual(len(ids), 20)
        self.assertEqual(ids[0], "cp-0023")

    def add_links(self):
        """Links between top-level models and across services, as real games have."""
        self.lua_exec("""
            local ws = game:GetService("Workspace")
            local car = Instance.new("Model"); car.Name = "Car"; car.Parent = ws
            local body = Instance.new("Part"); body.Name = "Body"; body.Parent = car
            car.PrimaryPart = body
            local weld = Instance.new("WeldConstraint"); weld.Name = "ToPlatform"
            weld.Part0 = body; weld.Part1 = ws.Map.Platform2; weld.Parent = car
            local rs = game:GetService("ReplicatedStorage")
            local ref = Instance.new("ObjectValue"); ref.Name = "SpawnCar"
            ref.Value = car; ref.Parent = rs
        """)

    def test_links_between_parts_survive_a_restore(self):
        self.add_links()
        before = self.dump()
        self.assertIn("Part1->Game.Workspace.Map.Platform2", before)
        self.run_cmd("save")
        self.wreck()
        self.run_cmd("restore", "cp-0001")
        self.assertEqual(self.dump(), before)

    def test_saved_links_point_inside_the_checkpoint(self):
        self.add_links()
        self.run_cmd("save")
        full = self.mock.dump(self.game, "__none__")
        stored = [l for l in full.splitlines() if "ObjectValue SpawnCar" in l]
        self.assertEqual(len(stored), 2)
        self.assertIn(f"Value->Game.ServerStorage.{STORE}.cp-0001.Workspace.Car", stored[1])

    def test_errors_are_plain_messages(self):
        self.assertIn("no playable checkpoint", self.run_cmd("restore")["error"])
        self.assertIn("unknown checkpoint", self.run_cmd("restore", "cp-9999")["error"])
        self.assertIn("save one first", self.run_cmd("mark")["error"])

    def test_studio_undo_waypoints_are_set(self):
        self.run_cmd("save")
        self.run_cmd("restore", "cp-0001")
        points = list(self.lua_exec('return game:GetService("ChangeHistoryService").Waypoints').values())
        self.assertIn("last-playable: saved cp-0001", points)
        self.assertIn("last-playable: restored cp-0001", points)

    def test_label_cannot_inject_code(self):
        nasty = '"); game:GetService("Workspace").Map:Destroy() --\n]]'
        out = self.run_cmd("save", nasty)
        self.assertEqual(out["label"], nasty)
        self.assertIn("Platform1", self.dump())


class CommandTest(unittest.TestCase):
    def test_chunk_ends_with_one_call(self):
        text = command.chunk("list")
        self.assertTrue(text.rstrip().endswith('return LastPlayable.run(game, "list", nil)'))
        self.assertEqual(text.count("return LastPlayable\n"), 0)

    def test_unknown_command_is_refused(self):
        with self.assertRaises(ValueError):
            command.chunk("format_c_drive")

    def test_lua_string_escapes(self):
        self.assertEqual(command.lua_string('a"b\\c\n'), '"a\\"b\\\\c\\010"')


if __name__ == "__main__":
    unittest.main()
