# RainPocket

An open, **solar-electric, lighter** machine for drilling **zaï planting pits**: small basins that catch rainwater and compost so millet, sorghum or maize survive dry spells in the Sahel. It is an independent redesign whose ideas are inspired by [Practica's Zainer (reference design)](https://www.practica.org/our-innovations/zainer/), a 5 hp petrol auger on a two-wheeled cart. RainPocket swaps the petrol engine for a battery-electric drive, aims to cut weight, and since v0.2 **drives itself from pit to pit**: two hub motors drive it along the pit grid, an electric lift lowers the auger, it drills, lifts and moves on, while the operator walks alongside as a supervisor with a stop button.

**Live 3D simulation:** <https://robertboettchersf.github.io/rainpocket/> (the Ada core, compiled to WebAssembly, drives every number and every move; three.js draws it).

- Status: **v0.4 rough ground, stones, safety zone, stress test** — uneven seeded terrain with tip-over margin, stones (reverse / shift the pit / skip), stone-throw danger ring with supervisor interlock, soil patches and moisture, GNSS/encoder positioning error, a stress-test button, smooth clamped zoom and a chassis-mounted bumper. Before that, **v0.3 machine viewer, blueprints, step-through** — on the live page: **Machine** (3D parts from the OpenSCAD model, exploded view, click a part for mass, size, rating, material, cost and whether each value is a reference figure or an estimate), **Blueprints** (dimensioned side/top/front and auger/drivetrain sheets, SVG + PDF), **Actions** (one pit step by step, values from the Ada state machine), plus the v0.2 field simulation. See [STATUS.md](STATUS.md).
- Spec sheet (every figure with its source; unknowns marked TBD): [docs/SPEC.md](docs/SPEC.md)
- Energy budget (estimates labelled): [docs/ENERGY.md](docs/ENERGY.md)
- Drivetrain and reference design evolution: [docs/MECHANICS.md](docs/MECHANICS.md)
- Plan (phases 0–7): [docs/PLAN.md](docs/PLAN.md) · Open questions: [docs/QUESTIONS.md](docs/QUESTIONS.md)

## Self-driving cycle (v0.4)

drive → slow approach → stop on the pit (wheel encoders) → align (the auger carriage corrects the encoder error) → lower auger (electric lift; manual seesaw kept as fallback) → drill → lift → ready check (auger up, rpm 0) → drive. v0.4: a stone stalls the auger → reverse and retry → shift the pit 10 cm → skip; on a slope the tip-over margin slows or stops the machine; the auger stops while anyone is inside the stone-throw danger zone. Safety layers, highest first: STOP button / dead-man (latched until Reset), bumper or obstacle (wait, then carry on), stall → reverse → retry, limp mode, low battery → drive back to the swap point. With **drip irrigation** the cart straddles one lateral (track width = lateral spacing, 0.8–1.5 m) and drills one row beside it; pits that would come too close to a pipe (the header) are refused, never drilled.

## Power

- **48 V LiFePO4 swap packs**: 100 Ah (≈ 5.1 kWh, ≈ 4.35 kWh usable at 85 %) or 50 Ah. 
- **Fallback**: 4 × 12 V 60 Ah car batteries in series, used to 50 % (≈ 1.44 kWh), heavier.
- The simulation assumes packs start charged and counts swaps. A **solar charging station** is a future item (docs/PLAN.md).

Half acre (2023 m², 0.7 m spacing, crusted soil, stand-in model): about **3,970 pits in 6.1 h on one 100 Ah pack (≈ 3.9 kWh, ≈ 0.98 Wh per pit)**; 2 swaps with car batteries. Full table in [docs/ENERGY.md](docs/ENERGY.md).

## Design rules

The machine must stay **field-repairable**, like the reference design (praised by West African partners as fully mechanical and easy to maintain; [IFDC, 2026-08-06](https://ifdc.org/2026/08/06/building-regional-capacity-to-scale-up-the-zainer-for-land-restoration-across-west-africa/)):

- sealed but simple electronics, standard parts (bolt-on motor, standard V-belt and pulleys, common connectors and fuses);
- a plain mechanical belt drive by default;
- no phone or app needed to operate;
- a fault-tolerant **limp mode** (low battery or a sensor fault: drill slower, never silently stop working without telling the operator);
- dead-man handle / STOP button: let go or press and the machine stops.

## Scope

In: specs and energy model, parametric OpenSCAD blueprints, Plain Ada controller (motor state machine, battery protection, hole counter, sensors, simple UI) with a host simulator, and later a browser 3D visualisation (Ada → WebAssembly).

Out, for now: building and field-testing hardware, certification, manufacturing and sales. Those need a workshop and soil trials (PLAN.md, phase 7).

## Build and test

Control software (GNAT 12.3 or 14 and gprbuild on the PATH; contracts on, warnings are errors):

```
cd software
./test.sh
```

Expected output: `smoke: 46 ok`, then the stand-in simulator summary (drill-only Wh per pit and the half-acre table). The native build alone is `gprbuild -P rainpocket.gpr` in `software/`.

Live page (AdaWebPack 24 at `~/toolchains/adawebpack-24` and `wasm-ld`; Python 3 for embedding):

```
./build.sh                      # -> docs/index.html + docs/version.txt
python3 tools/smoke_web.py      # optional headless browser check of all four views (needs Playwright)
```

Open `docs/index.html` through any web server (e.g. `python3 -m http.server -d docs`).

Part data and drawings (OpenSCAD on the PATH; Playwright for the PDF), run before `./build.sh` after changing the model:

```
python3 tools/gen_parts.py      # one STL per part -> docs/models/, hardware/parts.json (sizes from the SCAD)
python3 tools/blueprints.py     # hardware/drawings/{side,top,front,detail}.svg + PDF, copied to docs/drawings/
```

Single source of truth: geometry and derived dimensions come from `hardware/rainpocket_cart.scad`; materials, ratings, costs and the reference/estimate tags from `hardware/parts_src.json`. The page embeds the generated `hardware/parts.json`.

Cart model (OpenSCAD 2021.01 or later):

```
cd hardware
openscad -o preview.png --imgsize=1200,800 --camera=550,150,250,60,0,35,5200 rainpocket_cart.scad
```

Previews: `preview.png` (v0.3: hub motors, lift actuator beside the auger column, outrigger rail, controller and bumper, LFP pack, straddling a drip lateral), `preview-car-batteries.png` (`-D 'battery="car4"' -D lateral_spacing=1500`), and the v0.1 cart (`-D autonomy=false`): `preview-drivetrain.png` (two-stage belt close-up), `preview-red-direct-panel.png`. Variants: `-D belt_stages=1`, `-D 'variant="red"'` (pillow-block column, oval shroud, V handlebars), `-D 'drive="direct"'` (geared motor on the auger), `-D show_panel=true`.

## Layout

- `docs/` — spec, energy, mechanics, plan, questions, web-safe checklist, and the built live page (`index.html`, `version.txt`, `vendor/` three.js r160, MIT).
- `web/template.html` — page source; `build.sh` embeds the WebAssembly into it. `tools/` — embed script and browser smoke test.
- `hardware/` — `rainpocket_cart.scad` (all dimensions are named parameters, all estimated; `part=` and `view=` select one part or a 2D projection), `parts_src.json` + generated `parts.json`, `drawings/` (SVG + PDF) and preview PNGs.
- `software/src/` — Ada core (web-safe subset): `Rainpocket.Types`, `Rainpocket.Battery` (protection + pack chemistry profiles), `Rainpocket.Motor_Control`, `Rainpocket.Drive` (soil, drive and auger power), `Rainpocket.Field` (pit grid, drip laterals, keep-out), `Rainpocket.Autonomy` (self-driving cycle and safety layers), `Rainpocket.Api` (integer-only WebAssembly exports).
- `software/sim/` — host simulator with a stand-in soil/motor model (not measured data).
- `software/tests/` — smoke test.

## Licences

- Software: MIT ([LICENSE](LICENSE)), © Robert Boettcher.
- Hardware design files in `hardware/`: CERN-OHL-P-2.0 ([hardware/LICENSE](hardware/LICENSE)). Chosen as the permissive default; may change to CERN-OHL-S-2.0 if Robert prefers share-alike.

## Credit

Ideas inspired by Practica Foundation's Zainer (reference design) and the zaï practice of Sahelian farmers; RainPocket is an independent reimplementation, not affiliated with or endorsed by Practica. No Practica drawings, photos or text are included; figures are cited with links. Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step, following the `ada-bot-brain` rules.
