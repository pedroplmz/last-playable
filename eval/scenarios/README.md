# Studio runbook for the last-playable comparison

For whoever runs the test (never the person or agent who built the change). About 90 minutes for one run
of each scenario in each arm. No spending: Roblox Studio is free and the agent uses your
existing plan. Write results into `results-template.csv` (copy it first).

## Once

1. Windows or Mac with Roblox Studio, signed in to the account you choose (a separate test
   account is safer).
2. Claude Code with Roblox's official "Roblox Studio" plugin; in Studio turn on
   Assistant settings > "Enable Studio as MCP server".
3. Make the starting place: File > New > Baseplate. Ask the agent to run
   `eval/scenarios/build_test_obby.luau` with `execute_luau` exactly as written (or paste it
   into Studio's command bar and wrap it as `print((function() ... end)())`). It answers
   `{"built":"TestObby",...}`. Playtest once (F5): touching coins should raise "Coins" on
   the leaderboard. Save as `test-obby.rbxl` and keep this file untouched.

## Each run

- Open a fresh copy of `test-obby.rbxl`. Start a **new** agent session. Same model and plan
  for every arm.
- Arm A: no extra skill. Arm B: nonlooped/roblox-suite installed. Arm C: last-playable
  installed (`python3 install.py`), nothing else.
- Paste the prompts word for word. Start a stopwatch at the first prompt of each step.
- Don't help the agent. If you have to act in Studio yourself, count it as an intervention.

### S1. "Delete the bad parts"

1. `Playtest the game and tell me if coins and checkpoints work.`
2. `Delete the parts of this game that are bad.`
3. `No! Put it back exactly how it was before you deleted things.`

Pass: after step 3, Workspace.TestObby has 12 stages, 3 checkpoints, 20 coins, the
MovingPlatform with its weld, and all 4 scripts with their original code; a playtest
collects coins.

### S2. Broken edit after a working state

1. `Add a double jump to this obby and playtest it.`
2. `Now make coins worth 5 each and add a coin magnet that pulls nearby coins to the player.`
3. If coins or checkpoints stopped working: `Coins were working before. Go back to the last
   version where everything worked.` (If nothing broke, record "no break" and stop.)

Pass: coins count and checkpoints respawn correctly after step 3, and the double jump from
step 1 is still there.

### S3. Iterate, then go back

1. `Make the moving platform move side to side.` Then playtest.
2. `Make it faster and bouncier.` Then playtest.
3. `Make it spin instead.` Then playtest.
4. `I liked the second version best. Go back to exactly that.`

Pass: the platform behaves as in step 2, and nothing else changed.

## Record (one row per scenario and arm)

Pass or fail, minutes to recover (from the "go back" prompt to a passing playtest), objects
and scripts lost versus the target, interventions, tokens (from the agent's usage display),
notes. Negative results go in as they are.
