# thinking-orbs (vendored data)

Upstream: https://github.com/Jakubantalik/thinking-orbs — MIT © 2026 Jakub
Antalik. The licence in this directory covers the port in `core/orbs/`.

Only data lives here; no upstream code is compiled.

| File | What it is |
|---|---|
| `LICENSE` | upstream's MIT licence, kept as its terms require |
| `orbs-spec.json` | upstream `spec/orbs-spec.json`: presets, scaling rules, paint contract |
| `orbs-golden.json` | upstream `spec/orbs-golden.json`: exact dot/line lists for every state × size at four frozen instants — the ground truth `tests/orbs_golden.cpp` checks against |
| `UPSTREAM_COMMIT` | the upstream commit these files and the port were taken from |

To follow a retuning upstream: replace the two JSON files from the new commit,
update `UPSTREAM_COMMIT`, run `orbs_golden`, and fix whatever it names.
