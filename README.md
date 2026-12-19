# last-playable

**Get back the last version of your Roblox game that played, after an AI edit breaks it.** An
Agent Skill for Claude Code (Codex next) that checkpoints the game before risky changes, marks
the versions that actually played, and is built to put the last playable game back in one step.

Status: prototype 0.1.0. **Not yet tried in a real Roblox Studio session.**

What is verified, and where:

- Verified offline only: save, mark, diff and restore pass automated tests against a small mock
  of Roblox's instance API and inside [Lune](https://github.com/lune-org/lune), which reads and
  writes real place files. Both run in CI on every change.
- Not verified: real Studio `Clone()` behaviour, Terrain, object references outside a fixed
  list, plugin security limits on `execute_luau`, large games, and what happens when a restore
  itself fails part way. Any of these could lose work.
- Not covered by design: data stores, packages, place settings and unsaved Team Create drafts.

Until the Studio comparison in `eval/` has run, treat last-playable as an extra safety net, not
a guarantee. Keep saving or publishing versions in Studio as Roblox advises.

## Why this, first

Creators building games live with AI keep losing working games: in early December 2026 a
Brazilian streamer's Claude-built battle royale was deleted on stream after a "remove the bad
parts" request, and reaction videos about it passed 300K views. Roblox's official Studio agent
plugin says not every change can be undone from Studio and advises saving or publishing a
version by hand before bigger changes. None of the alternatives we checked (below) does this for
you. Sources: `eval/creator-failures.md`.

| Alternative | What it covers | Checkpoint / restore of the last playable game |
|---|---|---|
| Roblox Studio agent plugin (official, MIT) | MCP tools: edit, run Luau, playtest, screenshots | No. Advises manual "publish a version" |
| RoClicks skills (MIT) | Pipeline, UI, VFX, building, trailers, music | No |
| awesome-gamedev-agent-skills (Apache-2.0, 8.6k stars) | Engine skills for 12 engines, incl. Roblox | No |
| Tencent Game-Creation-Agents (Apache-2.0) | Idea to verified Phaser browser game; needs paid OpenAI and Volcengine APIs | No; browser only |

We reuse the official plugin for every Studio action and add only the missing piece.

## Install

1. Install Roblox's official plugin in your agent. In Claude Code, run `/plugin`, search for
   "Roblox Studio" and install it. For Codex, run
   `codex plugin marketplace add Roblox/roblox-studio-agent-plugin`. Then turn on
   "Enable Studio as MCP server" in Studio's Assistant settings.
2. From a clone of this repository, run `python3 install.py` for Claude Code, `python3 install.py --agent codex`
   for Codex, or `--agent both`. Add `--project <your game folder>` to install for one project
   only. `python3 install.py --uninstall` removes it. If you added files to the installed skill
   folder, move them somewhere safe before updating or removing it. An install with `--force`
   replaces the entire folder. Python 3.10+ must be on PATH.
3. Start a new agent session and say "make me an obby". The skill saves before risky edits
   and marks playable versions after clean playtests. Say "go back to the last version that
   worked" to restore.

`.claude-plugin/marketplace.json` is ready for when this folder becomes its own public repo, so
`/plugin marketplace add <owner>/<repo>` can install it; that path is untested until then.

The Codex path follows OpenAI's skill docs (`~/.agents/skills`) and has not been tried with
Codex yet.

## How it works

`scripts/command.py <command>` prints `scripts/last_playable.luau` with one command call at the
end. The agent passes it to the official `execute_luau` tool. Checkpoints are deep clones of
the game's services stored in `ServerStorage.LastPlayableCheckpoints`, where scripts never run.
Each save and restore sets a Studio undo waypoint, and every restore first saves the current
state, so a restore can be undone too.

## Tests

```sh
pip install lupa==2.6
python -m unittest discover -s tests
```

An offline demo of the whole story (build, "delete the bad parts", diff, restore) runs the
same way: `python3 eval/demo.py`.

Two layers of tests run the exact chunk the agent would send to Studio:

- `test_last_playable.py`: as Lua 5.1 (lupa) against a small mock of the Roblox instance API,
  for fast logic and edge-case tests.
- `test_lune_roundtrip.py`: inside [Lune](https://github.com/lune-org/lune) 0.11.2, whose
  Roblox instance model (rbx-dom) is the one Rojo and Lune use to read and write real place
  files. It also saves the game to a real `.rbxl` and reloads it before restoring. Set
  `LUNE=/path/to/lune` or put `lune` on PATH; CI installs it with a checksum.

Neither is Roblox Studio. What
the mock does not model, and how the real comparison will run, is in `eval/README.md`.

## Contributing

One skill, one Luau file, one Python helper, one test file. Keep the Luau in the Lua 5.1 subset
so the offline tests can run it. Add a failing test before a fix.
