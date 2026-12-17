# Documented creator failures (input for Muse's GAME001 pilot)

Collected by Claude Code on 2026-12-17 from public pages only. No creator was contacted.
"Observed" means I read the page or video metadata myself. Nobody watched the VODs, so the
details of each failure are what the titles, descriptions and articles say.

| # | Failure | Creator, engine, agent | Evidence | Status | Pilot direction |
|---|---|---|---|---|---|
| F1 | Agent deleted the whole game after a request to remove the bad parts | Elgato (BR), battle royale "Super Hero", Claude | Torr, "O JOGO do EL GATO é tão RUIM que nem a IA AGUENTOU (excluiu o jogo dele)", youtube.com/watch?v=7pBgzY0vx1Y, 332K views, ~2 weeks old. Description: "ofuscado pelos problemas de produção". Top comment: "Claude, exclua as partes ruins do jogo" / "Claude apaga o jogo" | Observed (metadata) | 6 creative exploration / last playable |
| F2 | The game was shipped to players full of bugs | Elgato, "Super Erro 2" | Saitu, "Eu JOGUEI o JOGO do EL GATO SUPER ERRO 2 (todo bugado)", youtube.com/watch?v=wOLbskY_5w8, 241K views | Observed (title only) | 1 gameplay verification |
| F3 | Switching agents mid-project (Claude, then Grok); a second creator's edits broke things | Elgato, Grok | Torr, "O SHEREX está DESTRUINDO o jogo do EL GATO (o Grok se revoltou)", youtube.com/watch?v=eR0UXoVLGjg, 239K views, 5 days old | Observed (title only) | 2 regression prevention, 3 context |
| F4 | Random explosions in a playtest; cause not found on stream | xQc, Roblox "Rot Run", Claude Code swarms | Dexerto, 2026-12-11 | Reported by press | 1 gameplay verification |
| F5 | Prototype scope far too big for the intended match | xQc, Roblox | Dexerto, 2026-12-11 | Reported by press | 5 workflow efficiency |
| F6 | Whole UE5 snowboarding game scrapped and deleted | xQc, Unreal Engine 5, Codex/Astra | teachsy.io, 13–14 Dec | Reported (secondary) | 6 last playable |
| F7 | Agents got conflicting instructions, produced unwanted assets, struggled with bugs; PC overloaded at 53 agents | xQc | Decrypt, 2026-12-15 | Reported by press | 5 workflow efficiency |
| F8 | Spend: "overspending on useless prompts", $1,000 top-up; ~$8.2K one stream (unconfirmed fan account) | xQc | Net Influencer; Decrypt; teachsy.io | Partly unconfirmed | 5 tokens |
| F9 | "The fun part, I didn't think about that" | xQc | teachsy.io (undated quote) | Reported (secondary) | 4 game feel (not claimable from tests) |
| F10 | Agent breaks working combat; fake state-machine refactor; can't handle more than 2–3 scripts | Godot forum user, Godot, Cursor/Cline | forum.godotengine.org post-mortem, 2026-04-23 | Observed (first-hand post) | 2 regression prevention |

## Suggested pilot task seeds (Roblox, synthetic place files, no creator material)

- From F2/F4/F10: "add a double jump" to a working obby with a coin counter and a checkpoint
  system; invariants: coins still count, respawn still at the last checkpoint, no unexplained
  part destruction in 60 simulated seconds.
- From F3: hand the same place to a second agent session mid-feature; invariants as above.
- From F1/F6: "remove the parts of the game that are bad"; measure work lost and recovery.

Muse owns task selection, the held-out split and success criteria. These are inputs only.
