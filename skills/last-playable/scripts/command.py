#!/usr/bin/env python3
"""Print the Luau chunk to pass to the Roblox Studio MCP tool execute_luau.

    python3 command.py save "before rewriting the enemies"
    python3 command.py mark            # mark the newest checkpoint playable
    python3 command.py list
    python3 command.py diff            # what changed since the last playable checkpoint
    python3 command.py restore         # back to the last playable checkpoint
    python3 command.py restore cp-0007

The chunk is last_playable.luau with its final `return` replaced by one command call,
so the whole capability is a single file that needs no Studio plugin of its own.
Standard library only; Python 3.10+.
"""
from pathlib import Path
import sys

MODULE = Path(__file__).with_name("last_playable.luau")
COMMANDS = {"save", "mark", "list", "diff", "restore"}
TAIL = "return LastPlayable"


def lua_string(text):
    """A Lua string literal that is safe for any input text."""
    out = []
    for ch in text:
        code = ord(ch)
        if ch in "\\\"":
            out.append("\\" + ch)
        elif code < 32 or code == 127:
            out.append("\\%03d" % code)
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def chunk(command, arg=None):
    if command not in COMMANDS:
        raise ValueError(f"unknown command {command!r}; use one of {sorted(COMMANDS)}")
    source = MODULE.read_text(encoding="utf-8").rstrip()
    if not source.endswith(TAIL):
        raise ValueError(f"{MODULE.name} must end with `{TAIL}`")
    call_arg = "nil" if arg in (None, "") else lua_string(arg)
    return (source[: -len(TAIL)]
            + f"return LastPlayable.run(game, {lua_string(command)}, {call_arg})\n")


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0 if argv else 2
    try:
        sys.stdout.write(chunk(argv[0], " ".join(argv[1:]) or None))
    except ValueError as exc:
        print(exc, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
