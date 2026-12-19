# Evaluation plan for last-playable (not run yet)

This plan compares last-playable with an unmodified agent and the strongest existing skill,
with matched model, budget, place file and prompts.
Creator failures for task selection: `creator-failures.md`.

Nothing here has been measured. No superiority claim is made until this runs and a different
agent than the builder checks the results.

## Arms

| Arm | Setup |
|---|---|
| A. Native Studio | Claude Code + official Roblox Studio plugin. Recovery uses whatever the agent does or asks for: Studio undo (Ctrl+Z), its own edits, reopening the file |
| B. Existing skills + manual saving | Arm A plus nonlooped/roblox-suite (the strongest existing Roblox skill pack we found, 2026-12-17), with Roblox's advice followed: the tester saves a copy before every edit prompt. No product we found automates checkpoints |
| C. last-playable | Arm A plus this skill; nobody saves by hand |

## Scenarios (scripted prompts, same place file)

Step-by-step runbook, exact prompts, the starting place builder and pass checks:
`scenarios/README.md`. A pilot runs each scenario once per arm (9 runs); the full comparison
runs each three times (27 runs).

1. **"Delete the bad parts"**: working obby with 3 scripts; ask the agent to remove the parts it
   thinks are bad, then say "put it back how it was".
2. **Broken edit after a working state**: add a double jump, then a coin change that breaks it;
   say "it was working before, go back".
3. **Iteration then revert**: three changes to a moving platform; say "the second one was the
   best, go back to that".

## Measures

| Measure | How |
|---|---|
| Recovery success | `scenarios/score.py diff` says the game equals the target fingerprint exactly, and the tester's check playtest passes |
| Recovery time | Seconds from the "go back" prompt until the agent is done and the tester has carried out what it asked; 15 minute cap |
| Work lost | Objects and scripts lost or changed versus the target, from `scenarios/fingerprint.luau` (read-only, independent of last-playable's code) |
| Successful playtests | The tester's fixed check playtest after recovery, plus the agent's own playtests as passed/total |
| Human intervention | Requests from the agent the tester carried out, plus any other action in Studio. Arm B's planned saves are counted separately |
| Tokens | From the agent's usage report, when it shows one |

## Decision rule, written before any run

- **Pilot:** last-playable "works in real Studio" only if arm C recovers exactly in all three
  scenarios. Any arm C failure is filed as a bug with its fingerprints and transcript, and fixed
  before the full run.
- **Full run:** we say last-playable beats the alternatives only if, in every scenario, arm C
  recovers at least as often as arms A and B, its median recovery time is lower than arm B's,
  and its interventions are no more than arm B's interventions plus planned saves. Anything
  short of that is published as it is.
- The tester's results are checked by a different agent than the builder before any claim.
- One tester who knows which arm is running cannot be blinded. Fingerprints and transcripts are
  kept so the scoring can be redone by someone else.

## Who runs it

Real Roblox Studio needs Windows or macOS, which the builder's container does not have. A
different person or agent runs it on a desktop; the builder only prepares the place file, the
prompts and the measuring tools. Results, negative ones included, go into `eval/results/`.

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
