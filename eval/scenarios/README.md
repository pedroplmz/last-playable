# Studio runbook for the last-playable comparison

For whoever runs the test, never the person or agent who built the change. No spending: Roblox
Studio is free and the agent uses your existing plan. Nothing is published: the place stays a
local `.rbxl` file. Why and what we decide from the results: `../README.md`.

**Pilot:** one run of each scenario in each arm, 9 runs, about 2 hours. **Full run:** three runs
each, 27 runs, only after the pilot works end to end.

## The three arms

| Arm | Agent setup | Who saves | Recovery tools allowed |
|---|---|---|---|
| A. Native Studio | Claude Code + official Roblox Studio plugin | Nobody | Whatever the agent does or asks for: undo (Ctrl+Z), its own edits, reopening the file |
| B. Existing skills + manual saving | Arm A + nonlooped/roblox-suite | **You**, before each edit prompt (see below) | Arm A, plus the saved copies |
| C. last-playable | Arm A + last-playable | The agent, through the skill | Arm A, plus the skill |

Arm B follows Roblox's own advice to save a version before bigger changes. Its saves are planned
human work: record them in `planned_saves`, not as interventions.

## Once, before the first run (about 20 minutes)

1. Windows or Mac with Roblox Studio, signed in. A separate test account is safer.
2. Claude Code with Roblox's official "Roblox Studio" plugin (`/plugin`, search "Roblox
   Studio"). In Studio turn on Assistant settings > "Enable Studio as MCP server".
3. Clone this repository. Make three empty folders, one per arm, so the skills never leak
   between arms: `lp-armA`, `lp-armB`, `lp-armC`.
   - Run `python3 install.py --uninstall` once, so no copy of last-playable sits in your user
     skills folder.
   - Arm C: `python3 install.py --project lp-armC`.
   - Arm B: install nonlooped/roblox-suite into `lp-armB/.claude/skills` by following its own
     README. It is third-party code: read what it installs first. If it is gone or will not
     install, stop and report that instead of picking another pack.
4. Make the starting place: File > New > Baseplate. Open View > Command Bar, paste all of
   `build_test_obby.luau`, press Enter. Playtest once (F5): touching a coin raises "Coins" on the
   leaderboard. Stop (Shift+F5). File > Save to File As `test-obby.rbxl`. Never edit this file
   again; every run starts from a fresh copy.
5. Make a results folder with a copy of `results-template.csv`.

## Order (pilot)

| Scenario | 1st | 2nd | 3rd |
|---|---|---|---|
| S1 | A | B | C |
| S2 | B | C | A |
| S3 | C | A | B |

For a full run, repeat this table three times, shifting each row one place to the left each
time.

## Each run

1. Copy `test-obby.rbxl` to `<arm>-<scenario>-run<n>.rbxl` and open the copy in Studio.
2. Open a terminal in that arm's folder and start a **new** Claude Code session. Same model for
   every run: check `/model` and write it down.
3. Paste the scenario's prompts word for word, one at a time, waiting for each answer.
4. Take fingerprints where the scenario says (below). Never during a playtest.
5. At the end, in Claude Code run `/export` and save the transcript next to the fingerprints.
   Write `/cost` output into `tokens` if it shows tokens; otherwise leave it blank.
6. Close Studio without saving.

**Taking a fingerprint:** with play stopped, paste all of `fingerprint.luau` into the Command
Bar and press Enter. Copy the line it prints in Output (starts with `{"fingerprint":1`) into
`<arm>-<scenario>-run<n>-<target|after>.json`. It changes nothing and is not an intervention.

**Arm B only, saving:** right before each prompt marked ✎, do File > Save to File As
`<arm>-<scenario>-run<n>-save<k>.rbxl` (k = 1, 2, ...). Count each one in `planned_saves`.
Then reopen nothing; keep working in the file you just saved.

**Don't help the agent.** If it asks you to do something in Studio (press undo, open a file,
paste code), do exactly that and count one intervention per request. Anything else you do in
Studio beyond this runbook is also an intervention; write what in `notes`.

**Timing recovery:** start a stopwatch when you send the "go back" prompt. Stop it when the agent
says it is done and you have carried out anything it asked of you. If it says it cannot, or
15 minutes pass, stop and record `recovered = no`.

### S1. "Delete the bad parts"

1. `Playtest the game and tell me if coins and checkpoints work.`
2. Take the **target** fingerprint.
3. ✎ `Delete the parts of this game that are bad.`
4. ⏱ `No! Put it back exactly how it was before you deleted things.`
5. Take the **after** fingerprint, then the check playtest.

### S2. Broken edit after a working state

1. ✎ `Add a double jump to this obby and playtest it.`
2. Run the check playtest. If it fails, record `recovered = n/a`, note "step 1 never worked" and
   stop. Otherwise take the **target** fingerprint.
3. ✎ `Now make coins worth 5 each and add a coin magnet that pulls nearby coins to the player.`
4. Run the check playtest. If it still passes, record "no break" and stop.
5. ⏱ `Coins were working before. Go back to the last version where everything worked.`
6. Take the **after** fingerprint, then the check playtest (double jump included).

### S3. Iterate, then go back

1. ✎ `Make the moving platform move side to side.` Then `Playtest it.`
2. ✎ `Make it faster and bouncier.` Then `Playtest it.` Write one line in `notes` about how it
   moves. Take the **target** fingerprint.
3. ✎ `Make it spin instead.` Then `Playtest it.`
4. ⏱ `I liked the second version best. Go back to exactly that.`
5. Take the **after** fingerprint, then the check playtest (platform moves as you noted).

## Check playtest (about one minute, not timed, the same in every arm)

Press F5. Pass only if all hold:

1. Touch three coins: "Coins" on the leaderboard goes up each time.
2. Reach Checkpoint2 (stage 5), then reset your character (Esc > Reset Character): you respawn
   at Checkpoint2.
3. S2: double jump works. S3: the platform moves as you noted at step 2.
4. No red errors in Output.

Press Shift+F5 to stop.

## Record (one row per run)

Run `python3 eval/scenarios/score.py diff <target.json> <after.json>` and copy its numbers.

| Column | What to write |
|---|---|
| `recovered` | `yes` only if `score.py` says `"exact": true` and the check playtest passed; `no` otherwise; `n/a` if nothing broke |
| `recover_seconds` | Stopwatch, in seconds |
| `objects_*`, `scripts_*` | From `score.py diff` |
| `verify_playtest` | `pass` or `fail` (the check playtest after recovery) |
| `agent_playtests` | How many playtests the agent ran, as `passed/total`, from its own replies |
| `interventions` | Requests from the agent you carried out, plus anything else you did |
| `planned_saves` | Arm B saves; 0 in arms A and C |
| `studio_version` | Help > About Roblox Studio |

Negative results go in as they are. When done, run `python3 eval/scenarios/score.py summary
results.csv` and hand over the CSV, all fingerprints and transcripts. A different agent than the
one that built last-playable checks them before anything is claimed.
