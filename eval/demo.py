#!/usr/bin/env python3
"""Offline demo of last-playable: build a small obby, break it, get it back.

Runs the exact Luau chunks the agent would send to Roblox Studio, against the mock Roblox
API used by the tests (tests/mock_roblox.lua). It shows the workflow, not real Studio.

    pip install lupa==2.6
    python3 prototypes/game001/eval/demo.py
"""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "skills" / "last-playable" / "scripts"))
import command  # noqa: E402

try:
    from lupa import lua51
except ImportError:
    sys.exit("This demo needs lupa: pip install lupa==2.6")

BUILD = """
local ws = game:GetService("Workspace")
local map = Instance.new("Model"); map.Name = "Obby"; map.Parent = ws
for i = 1, 12 do local p = Instance.new("Part"); p.Name = "Stage" .. i; p.Parent = map end
local sss = game:GetService("ServerScriptService")
for _, n in ipairs({"Checkpoints", "Coins", "Leaderboard"}) do
  local s = Instance.new("Script"); s.Name = n; s.Source = "-- " .. n .. " logic"; s.Parent = sss
end
"""
WRECK = """
for _, name in ipairs({"Workspace", "ServerScriptService"}) do
  for _, c in ipairs(game:GetService(name):GetChildren()) do
    if c.ClassName ~= "Terrain" and c.ClassName ~= "Camera" then c:Destroy() end
  end
end
"""


def main():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    mock = lua.execute((ROOT / "tests" / "mock_roblox.lua").read_text(encoding="utf-8"))
    g = lua.globals()
    g.Instance = mock.Instance
    g.game = mock.game()

    def step(text, cmd=None, arg=None, code=None):
        print(f"\n> {text}")
        if code:
            lua.execute(code)
        if cmd:
            out = json.loads(lua.execute(command.chunk(cmd, arg)))
            print("  " + json.dumps(out, sort_keys=True))
            return out
        return None

    step("Creator: make me an obby with coins and checkpoints (agent builds it)", code=BUILD)
    step("Agent playtests: no errors, coins and checkpoints work -> save a checkpoint",
         "save", "obby v1 works")
    step("Agent marks it playable", "mark")
    step('Creator: "Claude, delete the bad parts of the game" (agent deletes everything)', code=WRECK)
    d = step('Creator: "you deleted my game!" -> agent compares with the last playable version', "diff")
    print(f"  Agent: {d['scriptsThen'] - d['scriptsNow']} scripts and "
          f"{d['instancesThen'] - d['instancesNow']} objects are gone since the last playable version.")
    r = step("Agent restores the last playable version", "restore")
    after = step("Agent checks again", "diff")
    ok = after["instancesNow"] == after["instancesThen"] and after["scriptsNow"] == after["scriptsThen"]
    print(f"\n  Agent: back to {r['restored']}. To undo this restore: restore {r['undoWith']}.")
    print(f"\nResult: {'game restored' if ok else 'RESTORE DID NOT MATCH'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
