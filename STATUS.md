# Status

## v0.4 — rough ground, stones, safety zone, stress test (2026-11-29)

- Physics and decisions in the Ada core (new `Rainpocket.Terrain`); three.js only draws.
  1. **Uneven terrain**: seeded heightfield (4 m swells, 1 m bumps, 0.75 m furrows, a rut pair every 7 m), four settings Flat / Gentle / Rough (default) / Steep (slopes up to ~8°). Cart pitch/roll from the two wheel contacts and a new rear caster; wheels, pits, drip pipes, emitters and the supervisor follow the ground; pit depth is measured from the local surface (the lift absorbs ground gaps from −120 to +150 mm, else the pit is refused).
  2. **Tip-over**: CoG from the parts (column with lift height, lift/outrigger, auger motor, chassis, pack mass); static margin to the support triangle on the slope; reserve angle; warn < 210 ‰, slow < 140 ‰ (half speed), refuse < 90 ‰ (pit skipped). HUD shows margin, reserve angle, state, pitch/roll, near-tip events and slope skips.
  3. **Stones**: seeded stone field (250 mm cells; probability by soil; 30–129 mm; near-surface stones drawn). Torque spike → reverse + retry; a small stone comes out; a big one (≥ 80 mm) → lift, shift the pit 100 mm, retry; still blocked → skip. Readouts hit / shifted / skipped; struck stones and first attempts drawn at the pit; Actions has an 8th step "Stone" (demo pits 2–4: small stone, shift, skip).
  4. **Soil**: soft / medium / hard patches (drawn as soil colour) and Dry / Normal / Wet moisture change torque, crust, rolling resistance and wheel slip.
  5. **Positioning**: RTK GNSS (±15 mm, 1 Hz) + encoders, or encoders only (slip drift, reset at the headland). Pits are drilled where the machine really is; position error and pit-spacing error mean/max in the HUD.
  6. **Stress test**: button with 5 / 20 / 50 runs of the selected field, random seeds for terrain, stones and soil, in a Web Worker (main-thread fallback one run per task); mean and worst for pits, hours, kWh, refused, stones, near-tip events, swaps, interlock stops, stones thrown, unfinished runs.
  7. **Fixes**: camera zoom (Field, Machine, Actions) is now proportional to the wheel delta, smoothed, clamped (field 1.5 m … max(60, 2.5 × side + 30) m; Machine 0.6–8 m; Actions 0.35–4 × the step view), fog and far plane follow the distance so zooming out never blanks the scene. Bumper bolted to the chassis: cross beam, side stays 0.6 m either side (outside the shroud), diagonal braces from the rails, clamps and gussets, bar 0.55 m ahead of the auger; same in the SCAD (`bumper()` part, own entry in the Machine viewer and the drawings).
  8. **Stone throw safety**: tip speed 3.0 m/s at 290 rpm (Ø200 mm); thrown stones fly ballistic (drawn with their arc); the shroud skirt (toggle, live) holds 75 % and halves the speed of the rest; danger ring around the auger (1.35 m without skirt, 0.60 m with); the supervisor's position is tracked (tag) and the auger interlock stops drilling while anyone is inside; "Supervisor steps in" button; readouts thrown / held / max throw and interlock stops.
- Smoke: `software/test.sh` → `smoke: 80 ok`, 0 warnings (new: terrain determinism and slope bound, stability cases, demo stones incl. shift and skip, ejection with/without skirt, interlock, RTK vs encoders, soil patches/moisture, steep LFP 50 run, API options). Browser: `tools/smoke_web.py` → 89 checks ok, 0 console errors (incl. clearance sweeps on flat and steep ground, zoom clamps with the scene still rendered, stress test in a worker without freezing the UI, all 8 Actions steps).
- Half acre stress test (20 random seeds, rough ground, crusted, LFP 100 Ah, RTK, skirt; native): drip off mean (worst) 3,942 (3,935) pits, 6.20 (6.32) h, 3.92 (4.07) kWh, 27 (34) refused, 87 (112) stones; drip on 2,774 (2,763) pits, 4.29 (4.32) h, 2.76 (2.85) kWh, 61 (72) refused, 64 (84) stones; 0 near-tip events, 0 swaps.
- Test: <https://rawcdn.githack.com/RobertBoettcherSF/rainpocket/5a2b642e673a147e69fa03b10cc126d7ebb30de4/docs/index.html> (stamp `v0.4 b20261129-1846 73c3cde`) · live: <https://robertboettchersf.github.io/rainpocket/>
- Open: stand-in soil and stone model; CoG and masses estimated (Ada chassis mass not yet synced with the parts list, which grew by the 6 kg bumper); terrain is synthetic, not a survey.

## v0.3.1 — nothing passes through the auger (2026-11-29)

- Bug (Robert, live v0.3 d15b0bf): "the yellow bar is still in the driller". It was the sim's **front bumper**: a yellow 0.7 m bar fixed to the rotating body 50 mm ahead of the auger axis, so it ran straight through the column (drip off) or ended at the shroud (drip on, the "yellow block at the base"). The "yellow rod on top of the column" in Actions was the yellow lift-actuator body 230 mm beside the column, seen exactly edge-on because the Actions camera looked along the column–actuator line. The v0.3 fix only moved the actuator and was checked by eye; the bumper (from v0.2) was never tested against the auger.
- Fix (one scene builder `placeMachine` serves Field and Actions; Machine/Blueprints come from the SCAD):
  - Bumper now world-aligned like the auger, 0.5 m ahead of the axis (matches the SCAD bumper, 490 mm ahead), arms outside the shroud.
  - Outrigger arm runs along the heading beside the column plus a cross piece behind the shroud (the old diagonal arm crossed the cutter path with drip off).
  - Lift actuator grey (sim, `parts_src.json`, viewer, blueprints) so no yellow part sits near the column; Actions camera three-quarter front so the actuator reads as beside the column.
  - SCAD: the manual belt-clutch lever rod is only built when `autonomy=false`; with the pit offset it crossed over the auger head (Machine view).
- Self-test: `rp.clearance` — zone A (Ø200 mm cutter path, −0.20…+0.51 m) and zone B (Ø320 mm drive head, up to 150 mm above the lifted column top) around the auger axis. Field and Actions: every visible non-auger mesh's world box at phases 2, 3, 15, 4, 5, 6, 16, both row directions, drip on and off (~1,400 checks each); Actions also at every step; Machine: every STL triangle edge sampled at 10 mm, both battery variants. `tools/smoke_web.py` fails on any hit (11 failures on the v0.3 page, 0 now).
- Smoke: `software/test.sh` → `smoke: 46 ok`, 0 warnings. Browser: `tools/smoke_web.py` → 44 checks ok, 0 console errors.
- Test: <https://rawcdn.githack.com/RobertBoettcherSF/rainpocket/c57a219f606891ef37e650d0e3161a7ed27b22e6/docs/index.html> (stamp `v0.3 b20261129-1350 f582a54`) · live: <https://robertboettchersf.github.io/rainpocket/>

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

## Release notes (formerly in the README)

Status: **v0.4 rough ground, stones, safety zone, stress test** — uneven seeded terrain with tip-over margin, stones (reverse / shift the pit / skip), stone-throw danger ring with supervisor interlock, soil patches and moisture, GNSS/encoder positioning error, a stress-test button, smooth clamped zoom and a chassis-mounted bumper. Before that, **v0.3 machine viewer, blueprints, step-through** — on the live page: **Machine** (3D parts from the OpenSCAD model, exploded view, click a part for mass, size, rating, material, cost and whether each value is a reference figure or an estimate), **Blueprints** (dimensioned side/top/front and auger/drivetrain sheets, SVG + PDF), **Actions** (one pit step by step, values from the Ada state machine), plus the v0.2 field simulation. See [STATUS.md](STATUS.md).
