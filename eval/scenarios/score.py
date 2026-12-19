#!/usr/bin/env python3
"""Score the Studio comparison. Standard library only; Python 3.10+.

    python3 score.py diff target.json after.json    # work lost after one recovery
    python3 score.py summary results.csv            # one line per arm and scenario

`target.json` and `after.json` are lines printed by fingerprint.luau. `diff` prints JSON with the
objects and scripts lost or changed versus the target, and `exact` (true only if nothing was lost,
changed or added). Objects that share a path (two children with the same name) are compared as a
group, so their order in Studio does not matter.
"""
import csv
import json
from pathlib import Path
import statistics
import sys

SCRIPT_CLASSES = ("Script", "LocalScript", "ModuleScript")


def load(path):
    text = Path(path).read_text(encoding="utf-8-sig").strip()
    start = text.find("{")
    if start < 0:
        raise ValueError(f"{path}: no fingerprint found (expected a line starting with {{)")
    data = json.loads(text[start:])
    if data.get("fingerprint") != 1 or not isinstance(data.get("items"), dict):
        raise ValueError(f"{path}: not a fingerprint.luau version 1 result")
    return data


def _is_script(sig):
    return sig.split("|", 1)[0] in SCRIPT_CLASSES


def diff(target, after):
    t_items, a_items = target["items"], after["items"]
    out = {"objects_lost": 0, "objects_changed": 0, "objects_added": 0,
           "scripts_lost": 0, "scripts_changed": 0, "scripts_added": 0,
           "lost": [], "changed": [], "added": []}

    def bump(kind, path, sigs):
        for sig in sigs:
            out[f"objects_{kind}"] += 1
            if _is_script(sig):
                out[f"scripts_{kind}"] += 1
            out[kind].append(f"{path} {sig.split('|', 1)[0]}")

    for path in sorted(set(t_items) | set(a_items)):
        t = list(t_items.get(path, []))
        a = list(a_items.get(path, []))
        for sig in list(t):
            if sig in a:
                t.remove(sig)
                a.remove(sig)
        paired = min(len(t), len(a))
        bump("changed", path, t[:paired])
        bump("lost", path, t[paired:])
        bump("added", path, a[paired:])
    out["exact"] = not (out["lost"] or out["changed"] or out["added"])
    out["target_counts"] = target.get("counts", {})
    out["after_counts"] = after.get("counts", {})
    return out


def _num(row, key):
    value = (row.get(key) or "").strip()
    return float(value) if value else None


def summary(rows):
    groups = {}
    for row in rows:
        groups.setdefault((row["arm"].strip(), row["scenario"].strip()), []).append(row)
    lines = ["arm scenario runs recovered median_recover_s mean_objects_lost mean_scripts_lost "
             "verify_playtests_passed mean_interventions"]
    for (arm, scenario), group in sorted(groups.items()):
        def values(key):
            return [v for v in (_num(r, key) for r in group) if v is not None]

        recovered = sum(1 for r in group if r.get("recovered", "").strip().lower() == "yes")
        played = sum(1 for r in group if r.get("verify_playtest", "").strip().lower() == "pass")
        secs = values("recover_seconds")
        def pair(a, b):
            out = []
            for r in group:
                x, y = _num(r, a), _num(r, b)
                if x is not None or y is not None:
                    out.append((x or 0) + (y or 0))
            return out
        lost = pair("objects_lost", "objects_changed")
        scripts = pair("scripts_lost", "scripts_changed")
        hands = values("interventions")

        def fmt(xs, fn):
            return f"{fn(xs):.1f}" if xs else "-"
        lines.append(f"{arm} {scenario} {len(group)} {recovered}/{len(group)} "
                     f"{fmt(secs, statistics.median)} {fmt(lost, statistics.mean)} "
                     f"{fmt(scripts, statistics.mean)} {played}/{len(group)} "
                     f"{fmt(hands, statistics.mean)}")
    return "\n".join(lines)


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) == 3 and argv[0] == "diff":
        print(json.dumps(diff(load(argv[1]), load(argv[2])), indent=2))
        return 0
    if len(argv) == 2 and argv[0] == "summary":
        with open(argv[1], newline="", encoding="utf-8") as f:
            print(summary(list(csv.DictReader(f))))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
