---
name: last-playable
description: Use when building or editing a Roblox game in Roblox Studio through the Studio MCP tools (execute_luau, multi_edit, start_stop_play). Saves a checkpoint of the whole game before risky edits, marks it playable after a clean playtest, and puts the last playable game back in one step when an edit breaks or deletes things.
---

# Last playable

Keep a working copy of the game to go back to. Roblox Studio cannot undo every change an agent
makes, and creators have lost whole games to one "delete the bad parts" request. This skill
aims to make that recoverable in one step. It has been tested offline, not yet in real Studio:
never promise the creator that nothing can be lost. Say what a checkpoint covers (Limits,
below) and suggest they also save or publish a version in Studio before big changes.

You need the official Roblox Studio MCP server (the "Roblox Studio" plugin, with "Enable Studio
as MCP server" turned on). Every command below prints a Luau chunk. Pass that chunk **unchanged**
as the `code` of the `execute_luau` tool. Never edit it by hand and never write your own copy.

```sh
python3 <this skill's folder>/scripts/command.py <command> [argument]
```

| Command | What it does |
|---|---|
| `save "<label>"` | Checkpoint the whole game now |
| `mark` | Mark the newest checkpoint as playable |
| `diff` | Compare the game now with the last playable checkpoint |
| `restore` | Put the last playable checkpoint back |
| `restore cp-0007` | Put a specific checkpoint back |
| `list` | Show checkpoints, newest first |

Each prints one line of JSON. Read it; do not guess the result. Run `save` and `restore` only
while play is stopped, never during a playtest.

## When to act

1. **Start of a session:** `save "session start"`.
2. **Before any risky edit**, save with a label saying what you are about to do. Risky means:
   deleting anything, rewriting or replacing a script, editing more than two scripts at once,
   regenerating terrain or a map, or any request like "remove the bad parts", "start over" or
   "clean this up".
3. **After a clean playtest**, run `mark`. Clean means: `start_stop_play` started play, the
   game ran for at least 10 seconds, `get_console_output` shows no errors from the game's own
   scripts, and the feature you just built did what it should when you tried it. Then stop play.
   Never mark without a playtest.
4. **When something broke**, or the user says "undo", "go back", "it was working before" or
   "you deleted my game": run `diff` and tell the user in one line what changed (for example
   "6 scripts and 143 parts are gone since the last playable version"). Then run `restore`
   unless they asked for something else. Tell them the `undoWith` id, which brings back the
   state from just before the restore.
5. After `save` or `restore`, remind the user once per session to save the place (Ctrl+S), since
   checkpoints are stored inside the place file.

## What to tell the user

Plain words, one line each: what you saved, what you restored, how to undo it. Do not show the
Luau chunk.

## Limits (say these if they matter)

- Instances with `Archivable = false` are not copied. `save` lists them in `notCopied`, and
  `restore` leaves them where they are.
- Checkpoints cover these services: Workspace (including Terrain), Lighting, ReplicatedFirst,
  ReplicatedStorage, ServerScriptService, ServerStorage, StarterGui, StarterPack,
  StarterPlayer, Teams and SoundService. Data stores, packages published elsewhere, place
  settings and unsaved Team Create script drafts are not covered.
- Links between objects (welds, constraints, ObjectValues, PrimaryPart, Adornee, SoundGroup)
  are re-linked on save and restore. Other reference properties may still point at old copies.
- The 20 newest checkpoints are kept; the newest playable one is never removed. Each one makes
  the place file bigger.
