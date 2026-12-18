# Contributing

Thanks for helping creators keep their games.

- **Setup:** Python 3.10+, `pip install lupa==2.6`, and optionally [Lune](https://github.com/lune-org/lune)
  0.11.2 (`LUNE=/path/to/lune`) for the real place-file tests.
- **Run everything:** `python -m unittest discover -s tests` and `python eval/demo.py`.
- **Layout:** one skill (`skills/last-playable/SKILL.md`), one Luau file that does the work
  (`scripts/last_playable.luau`, kept to the Lua 5.1 subset so the offline tests can run it),
  one Python helper (`scripts/command.py`), and the installer (`install.py`).
- **Changes:** add a failing test first, then the fix. Say what you ran and what it printed.
- **Claims:** "faster", "safer" or "better than X" need a reproducible run in `eval/`, with
  negative results kept.
- **Bugs from real Studio sessions are the most valuable reports.** Include the Studio version,
  the agent, the command and its JSON output.
