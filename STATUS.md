# Status

## v0.1 — scaffold (2026-11-29)

- Done: research notes condensed into docs (SPEC, ENERGY, MECHANICS, PLAN, QUESTIONS); parametric OpenSCAD cart with orange/red variants, belt/direct drive, optional panel; Ada core (types, battery protection, motor state machine with dead-man, stall → reverse → retry, limp mode, faults, hole counter); host simulator with a stand-in soil model; smoke test.
- Smoke: `software/test.sh` → `smoke: 20 ok` (GNAT 14.2 on the bot's box; Robert-run on GNAT 12.3: pending).
- Simulator (stand-in model, not measured): ~1.2 Wh per pit, ~19–37 kWh/ha for 15,000–30,000 pits.
- Test: none yet (no browser build; 3D page is the next slice).
- Next: phase 1 energy budget review with Robert; phase 5 sensors/UI module; phase 6 WebAssembly 3D page.
- Blocked/unknown: every mechanical figure of the reference machine except hole size and throughput (docs/QUESTIONS.md).
