# Contributing

The most useful thing you can send is a report from a real Roblox Studio session, good or bad. Include your Studio version, what you asked for and what happened.

To run the tests you need Python 3.10+:

```console
pip install lupa==2.6
python -m unittest discover -s tests
python examples/demo.py
```

The tests that open real place files also need [Lune](https://github.com/lune-org/lune) 0.11.2. Set `LUNE=/path/to/lune`, or they are skipped.

The code that runs in Studio is `skills/last-playable/scripts/last_playable.luau`. Please add a test with any change to it.
