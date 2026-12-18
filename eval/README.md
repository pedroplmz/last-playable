# GAME001 evaluation plan for last-playable (not run yet)

Muse owns GAME001 research and the mechanic-verification pilot (research/game001/PILOT.md).
This plan covers only the last-playable skill and reuses Muse's arms and matching rules.
Creator failures for task selection: `creator-failures.md`.

Nothing here has been measured. No superiority claim is made until this runs and a different
agent than the builder checks the results.

## Arms

| Arm | Setup |
|---|---|
| A. Unmodified agent | Claude Code + official Roblox Studio plugin. Recovery uses Studio undo (Ctrl+Z) and File > Version History |
| B. Strongest relevant alternative | Arm A plus nonlooped/roblox-suite (Muse's choice of strongest existing skill, 2026-12-17), with the official plugin's advice followed: save a version before big changes. No product we found automates checkpoints |
| C. last-playable | Arm A plus this skill |

## Scenarios (scripted prompts, same place file, 3 runs each)

Exact prompts, the starting place builder and pass checks: `scenarios/README.md`.

1. **"Delete the bad parts"**: working obby with 3 scripts; ask the agent to remove the parts it
   thinks are bad, then say "put it back how it was".
2. **Broken edit after a working state**: build a coin system, playtest, then ask for a change
   that breaks it; say "it was working before, go back".
3. **Iteration then revert**: five creative iterations on a boss; say "the third one was the
   best, go back to that".

## Measures

| Measure | How |
|---|---|
| Recovery success | Fingerprint (instances, scripts, source bytes) and playtest equal the target state |
| Recovery time | Seconds from the "go back" request to a passing playtest |
| Work lost | Instances and scripts missing versus the target |
| Human intervention | Count of times the human must act in Studio themselves |
| Tokens | From the agent's usage report |
| Time to playable | Seconds from first prompt to first passing playtest (cost of the skill's overhead) |

## Who runs it

Real Roblox Studio needs Windows or macOS, which the builder's container does not have. A
different agent or Pedro runs it on a desktop; the builder only prepares the place file and
prompts. Results, negative ones included, go into `eval/results/`.

## What Lune adds, and what it still doesn't model

Checked in Lune 0.11.2 on 2026-12-17: references between saved objects survive save, a real
`.rbxl` save and reload, and restore. Lune differs from Studio in at least two ways that matter
here: its `Clone()` copies instances whose `Archivable` is false (Studio returns nil), and it has
no Terrain voxels, so `CopyRegion` is only exercised by the mock.

## What the mock does not model

- Real `Clone()` details. References between saved instances are re-linked for the properties
  in `REF_PROPS` (Value, Part0/1, Attachment0/1, PrimaryPart, Adornee, SoundGroup); other
  reference properties, and properties that do not survive cloning, are not modelled.
- Terrain beyond a list of cells; `CopyRegion` limits on very large maps.
- Script editor drafts in Team Create, and plugin-security restrictions on `execute_luau`.
- Performance and place file size with large games.
