# Status

## v0.3 — machine viewer, blueprints, step-through (2026-11-29)

- Done: page tabs **Field simulation / Machine / Blueprints / Actions**.
  - Machine: 13 part meshes exported per part from the SCAD (`tools/gen_parts.py`), assembled/exploded (animated), click a part or its name for size (model), mass (calc from model volume for steel parts, else est.), rating, material, est. cost, reference links; LFP pack ↔ 4 car batteries.
  - Blueprints: 4 A3 sheets (side 1:5, top 1:6, front 1:6, auger/drivetrain detail 1:6) projected per part from the SCAD with dimension lines, centre lines, title block and CERN-OHL-P notice (`tools/blueprints.py`); SVG + 4-page PDF in `hardware/drawings/` and `docs/drawings/`.
  - Actions: one pit in 7 steps (drive, slow approach, stop, align, drill down, retract, ready) with Play/Pause/Step, captions in 4 languages and live rpm, torque, current, depth, align error, step time from the Ada state machine (new `Aligning` and `Ready` phases).
  - Fixes: lift actuator moved beside the auger column (230 mm off the axis, clear of cutter and shroud) in the sim and the SCAD; supervisor figure (hi-vis vest, hat, stop pendant, label "Supervisor (stop button)"); drip pipes bolder/darker with visible emitters and wet spots; drip toggle prominent and **on by default**; SCAD outrigger now a side rail carrying the whole auger line (motor no longer overhangs), front bumper reaches the frame, frame tubes hollow (mass calc).
- Smoke: `software/test.sh` → `smoke: 46 ok`, 0 warnings. Browser: `tools/smoke_web.py` → 29 checks ok, 0 console errors.
- Half acre (stand-in, est.): 3,969 pits, 6.06 h, 3.88 kWh on LFP 100 Ah; the align and ready checks add ~0.3 s per pit. Ada machine mass 95 kg (parts list: 94.4 kg without pack).
- Test: <https://rawcdn.githack.com/RobertBoettcherSF/rainpocket/8b52fe15c3308d02368e255cc0ad3660b68a9d6a/docs/index.html> (stamp `v0.3 b20261129-1318 d15b0bf`) · live: <https://robertboettchersf.github.io/rainpocket/>
- Next: Robert's review of the part data and drawings; measured dimensions to replace the estimates.


## v0.2 — self-driving simulation (2026-11-29)

- Done: autonomy cycle (drive → approach → settle → lower → drill → lift → next pit; serpentine rows), safety layers (latched STOP/dead-man, bumper wait, stall reverse, limp mode, low-battery return and pack swap, fault → pit refused), drive and soil model, pack chemistry profiles (LFP 100 Ah / 50 Ah, 4 × 12 V lead-acid at 50 % DoD), drip laterals with keep-out (track = lateral spacing), integer-only WebAssembly API; live three.js page with HUD and controls; OpenSCAD hub motors, lift actuator, track parameter, pack/car-battery tray, drip lateral.
- Smoke: `software/test.sh` → `smoke: 42 ok`, 0 warnings (GNAT 14.2 on the bot's box). Browser: `tools/smoke_web.py` → 13 checks ok, no console errors (headless Chromium).
- Half acre (stand-in model, estimates): 3,969 pits, 5.7 h, 3.84 kWh, 0 swaps on LFP 100 Ah; 1 swap on LFP 50 Ah; 2 swaps on car batteries. Drip 1.0 m: 2,790 pits (45 refused near the header).
- Test: <https://rawcdn.githack.com/RobertBoettcherSF/rainpocket/cd3a12e98d85c7f66eb862578feac0df12635caf/docs/index.html> (stamp `v0.2 b20261129-1227 be71a89`) · live: <https://robertboettchersf.github.io/rainpocket/>
- Next: Robert tries the page; then real sensor model (encoder slip, GNSS/row guidance), solar charging station (PLAN).
- Assumed: packs start charged; no charging station in this slice.


## v0.1 — scaffold (2026-11-29)

- Done: research notes condensed into docs (SPEC, ENERGY, MECHANICS, PLAN, QUESTIONS); parametric OpenSCAD cart with orange/red variants, belt/direct drive, optional panel; Ada core (types, battery protection, motor state machine with dead-man, stall → reverse → retry, limp mode, faults, hole counter); host simulator with a stand-in soil model; smoke test.
- Smoke: `software/test.sh` → `smoke: 20 ok` (GNAT 14.2 on the bot's box; Robert-run on GNAT 12.3: pending).
- Simulator (stand-in model, not measured): ~1.2 Wh per pit, ~19–37 kWh/ha for 15,000–30,000 pits.
- Test: none yet (no browser build; 3D page is the next slice).
- v0.1.1 (2026-11-29): two-stage belt drive (~6–10:1 est.) in MECHANICS.md and the cart model (intermediate double pulley, spring tensioner, lever rod, rear stand, battery shelf); wheel load sizing; simulator belt 8:1, Kv 50 → ~1.23 Wh per pit (stand-in). Smoke: `smoke: 20 ok`.
- Next: phase 1 energy budget review with Robert; phase 5 sensors/UI module; phase 6 WebAssembly 3D page.
- Blocked/unknown: every mechanical figure of the reference machine except hole size and throughput (docs/QUESTIONS.md).
