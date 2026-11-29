# Plan

Approved by Robert (Go, 2026-11-29). Work one phase item at a time with a numbered plan and Go, as in the ada-bot-brain rules.

0. **Baseline and specs** — repo, README, STATUS, SPEC with sources and TBDs, QUESTIONS. *(v0.1: done)*
1. **Energy budget** — ENERGY.md from published figures; refine with measured data later. *(v0.1: first version)*
2. **Power hardware** — 48 V brushless motor 1.5–3 kW (est.), controller with current limit and reverse, 16s LiFePO4 swappable packs with BMS, station MPPT charger, fuses, IP-rated connectors; mechanical torque limiter or belt slip. Bill of materials with prices.
3. **Weight reduction** — frame wall/tube study in OpenSCAD, pack placement over the axle, mass table per part; needs the reference mass.
4. **Blueprints** — parametric OpenSCAD for frame, wheels, auger column (belt and direct), shroud, battery box, handlebar, spacing rods, panel mount; exports (STL/STEP via FreeCAD, 2D drawings for a welder). *(v0.1: first layout model; v0.3: per-part STL export and dimensioned SVG/PDF drawings generated from the SCAD — estimates, not for manufacture)*
5. **Ada control software** — core: motor state machine, battery protection, hole counter *(v0.1)*; self-driving cycle, drive model, pack chemistry profiles, drip keep-out *(v0.2: done in simulation)*; terrain, tip-over margin, stone handling, throw-zone interlock, soil variability, positioning error *(v0.4: in simulation)*; next: sensor filtering and plausibility, limp mode for sensor faults, operator display (LEDs/7-segment: pack level, pits, fault code), job log; target board choice; SPARK proofs only after features freeze.
6. **3D visualisation** — browser page, Ada → WebAssembly, githack test link: cart, drilling cycle, sliders for pack/soil/field, live energy and pits/day from the Ada core. *(v0.2: done, GitHub Pages; v0.3: machine viewer with part data, blueprints, step-through of the cycle; v0.4: terrain, stones, danger ring, stress test, smooth zoom)*
6b. **Future: solar charging station** — fixed PV array and MPPT charger at the cooperative charging the swap packs; sizing deferred until the pack choice and measured Wh per pit are known. The v0.2 simulation assumes charged packs.
7. **Physical prototyping (cannot be done in software)** — soil torque and energy per pit in real crust, belt and auger wear, dust/heat sealing of electronics at 40 °C+, pack behaviour in heat, frame fatigue, safety checks, farmer trials. Needs a workshop and a field site.

Design rule for every phase: field-repairable (standard parts, plain belt drive, no app, limp mode), see README.
