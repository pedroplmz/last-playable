# last-playable

An experiment: save a Roblox game before an AI agent changes it, mark the versions that actually played, and go back to the last good one.

**Not ready to rely on.** It passes offline tests against a mock and against real `.rbxl` files in [Lune](https://github.com/lune-org/lune). It has not been tried in a live Roblox Studio session. Keep saving versions in Studio.

## How it works

It is an Agent Skill for Claude Code. Before a risky edit, the agent copies the game's services into a folder in ServerStorage, where scripts don't run. After a clean playtest it marks that copy as playable. When something breaks, you say "go back to the last version that worked".

Every restore saves the current state first, so you can undo it.

## Try the offline demo

```console
pip install lupa==2.6
python3 eval/demo.py
```

It builds a small obby, deletes everything the way an agent might, and brings it back.

## Install in Claude Code

1. Install Roblox's official Studio plugin and turn on "Enable Studio as MCP server" in Studio's Assistant settings.
2. From a clone of this repository, run `python3 install.py`. Python 3.10+ is required.
3. Use a copy of your game, not the original.

`python3 install.py --uninstall` removes it. Codex support is written but untested.

## Help wanted

If you try it in Studio, tell us what happened in an [issue](https://github.com/pedroplmz/last-playable/issues), especially if it failed.

[How we test](eval/README.md) · [Contributing](CONTRIBUTING.md) · [MIT license](LICENSE)
