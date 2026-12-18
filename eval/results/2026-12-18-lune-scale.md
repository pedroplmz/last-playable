# Scale check in Lune, 2026-12-18

Internal QA, not a Studio measurement. Command: `lune run eval/bench_lune.luau <chunks>` with
chunks from `command.py save bench` and `command.py restore cp-0001`, Lune 0.11.2, Linux cloud
container. Synthetic games: models of 50 default Parts with one WeldConstraint each, and one
100-line Script per 500 parts.

## Before: reference fix-up tried every property on every copy (commit 030d863)

| parts | save (s) | restore (s) |
|---|---|---|
| 1000 | 0.11 | 0.21 |
| 5000 | 0.55 | 1.11 |
| 20000 | 2.25 | 4.42 |
| 50000 | 5.67 | 11.75 |

With the fix-up loop disabled, 20,000 parts took 0.17 s to save and 0.36 s to restore, so
over 90% of the time was failed property reads.

## After: properties checked only on classes that have them

| parts | save (s) | restore (s) | place before (KB) | +1 checkpoint (KB) | +5 checkpoints (KB) |
|---|---|---|---|---|---|
| 1000 | 0.02 | 0.04 | 1 | 1 | 2 |
| 5000 | 0.11 | 0.22 | 2 | 1 | 4 |
| 20000 | 0.42 | 0.86 | 6 | 3 | 11 |
| 50000 | 1.15 | 2.54 | 13 | 6 | 27 |

## Limits

- Lune timings are not Studio timings. Studio's `Clone()` and property access costs differ.
- Place sizes are optimistic: default Parts compress very well. Real builds with varied
  properties, meshes and unions will grow the place file more per checkpoint.
- No Terrain in Lune, so terrain copy cost is not measured.
