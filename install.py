#!/usr/bin/env python3
"""Install the last-playable skill for Claude Code and/or Codex.

    python3 install.py                    # Claude Code, for all your projects
    python3 install.py --agent codex      # Codex, for all your projects
    python3 install.py --agent both --project path/to/game   # one project only
    python3 install.py --uninstall        # remove what this installed

Claude Code reads skills from ~/.claude/skills (or <project>/.claude/skills). Codex reads them
from ~/.agents/skills (or <project>/.agents/skills). The skill also needs Roblox's official
Studio plugin; see README.md. Standard library only; Python 3.10+.
"""
import argparse
import filecmp
from pathlib import Path
import shutil
import sys

NAME = "last-playable"
SOURCE = Path(__file__).resolve().parent / "skills" / NAME
FILES = ["SKILL.md", "scripts/command.py", "scripts/last_playable.luau"]
FOLDERS = {"claude": ".claude/skills", "codex": ".agents/skills"}


def targets(agent, base):
    agents = ["claude", "codex"] if agent == "both" else [agent]
    return [(a, base / FOLDERS[a] / NAME) for a in agents]


def is_ours(dest):
    skill = dest / "SKILL.md"
    if not skill.is_file():
        return False
    head = skill.read_text(encoding="utf-8", errors="replace").split("\n", 3)[:3]
    return f"name: {NAME}" in head


def same(dest):
    return all((dest / f).is_file() and filecmp.cmp(SOURCE / f, dest / f, shallow=False)
               for f in FILES)


def managed_layout(dest):
    """Refuse whole-directory removal if anything is outside the installer layout."""
    files = {Path(f) for f in FILES}
    dirs = {parent for f in files for parent in f.parents}
    for item in dest.rglob("*"):
        rel = item.relative_to(dest)
        if item.is_symlink() or not ((rel in files and item.is_file()) or
                                     (rel in dirs and item.is_dir())):
            return False
    return True


def install(dest, force=False):
    if dest.is_symlink() or (dest.exists() and not dest.is_dir()):
        return "skipped", f"{dest} is not a regular directory; left alone"
    if dest.exists() and not is_ours(dest) and not force:
        return "skipped", f"{dest} exists and is not last-playable; use --force to replace it"
    if dest.exists() and same(dest):
        return "unchanged", str(dest)
    existed = dest.exists()
    if existed:
        if not force and not managed_layout(dest):
            return "skipped", f"{dest} contains unmanaged files; move them aside to update"
        shutil.rmtree(dest)
    for f in FILES:
        (dest / f).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(SOURCE / f, dest / f)
    return ("updated" if existed else "installed"), str(dest)


def uninstall(dest):
    if dest.is_symlink() or (dest.exists() and not dest.is_dir()):
        return "skipped", f"{dest} is not a regular directory; left alone"
    if not dest.exists():
        return "absent", str(dest)
    if not is_ours(dest):
        return "skipped", f"{dest} is not last-playable; left alone"
    if not managed_layout(dest):
        return "skipped", f"{dest} contains unmanaged files; move them aside to uninstall"
    shutil.rmtree(dest)
    return "removed", str(dest)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--agent", choices=["claude", "codex", "both"], default="claude")
    parser.add_argument("--project", help="install into this project only, not for all projects")
    parser.add_argument("--uninstall", action="store_true")
    parser.add_argument("--force", action="store_true", help="replace the entire existing skill directory when installing, including local additions")
    parser.add_argument("--home", help=argparse.SUPPRESS)  # for tests
    args = parser.parse_args(argv)
    base = Path(args.project).resolve() if args.project else Path(args.home or Path.home())
    if args.project and not base.is_dir():
        print(f"error: no such folder: {base}", file=sys.stderr)
        return 2
    failed = False
    for agent, dest in targets(args.agent, base):
        status, detail = uninstall(dest) if args.uninstall else install(dest, args.force)
        failed |= status == "skipped"
        print(f"{agent}: {status}: {detail}")
    if not args.uninstall and not failed:
        print("\nNext: install Roblox's official \"Roblox Studio\" plugin in your agent, turn on "
              "\"Enable Studio as MCP server\" in Studio, then start a new agent session.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
