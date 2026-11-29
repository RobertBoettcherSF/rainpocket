# RainPocket

An open, **solar-electric, lighter** machine for drilling **zaï planting pits**: small basins that catch rainwater and compost so millet, sorghum or maize survive dry spells in the Sahel. It is an independent redesign whose ideas are inspired by [Practica's Zainer (reference design)](https://www.practica.org/our-innovations/zainer/), a 5 hp petrol auger on a two-wheeled cart. RainPocket swaps the petrol engine for a battery-electric drive charged by the sun, and aims to cut weight.

- Status: **v0.1 scaffold** — specs, energy budget, plan, first parametric cart model, Ada controller core + simulator. See [STATUS.md](STATUS.md).
- Spec sheet (every figure with its source; unknowns marked TBD): [docs/SPEC.md](docs/SPEC.md)
- Energy budget (estimates labelled): [docs/ENERGY.md](docs/ENERGY.md)
- Drivetrain and reference design evolution: [docs/MECHANICS.md](docs/MECHANICS.md)
- Plan (phases 0–7): [docs/PLAN.md](docs/PLAN.md) · Open questions: [docs/QUESTIONS.md](docs/QUESTIONS.md)

## Solar approach

Drilling 15,000–30,000 pits per hectare needs more energy per day than a panel on the cart can collect (see ENERGY.md). So the baseline is:

1. **Charging station** at the cooperative or service provider: a fixed PV array (about 1–3 kWp, estimate) with an MPPT charger.
2. **Swappable LiFePO4 packs** (48 V class) carried on the cart where the petrol engine sat; one charges while another drills.
3. **Optional cart panel** for top-up and shade; not sized to run the machine alone.

## Design rules

The machine must stay **field-repairable**, like the reference design (praised by West African partners as fully mechanical and easy to maintain; [IFDC, 2026-08-06](https://ifdc.org/2026/08/06/building-regional-capacity-to-scale-up-the-zainer-for-land-restoration-across-west-africa/)):

- sealed but simple electronics, standard parts (bolt-on motor, standard V-belt and pulleys, common connectors and fuses);
- a plain mechanical belt drive by default;
- no phone or app needed to operate;
- a fault-tolerant **limp mode** (low battery or a sensor fault: drill slower, never silently stop working without telling the operator);
- dead-man handle: let go and the auger stops.

## Scope

In: specs and energy model, parametric OpenSCAD blueprints, Plain Ada controller (motor state machine, battery protection, hole counter, sensors, simple UI) with a host simulator, and later a browser 3D visualisation (Ada → WebAssembly).

Out, for now: building and field-testing hardware, certification, manufacturing and sales. Those need a workshop and soil trials (PLAN.md, phase 7).

## Build and test

Control software (GNAT 12.3 or 14 and gprbuild on the PATH; contracts on, warnings are errors):

```
cd software
./test.sh
```

Expected output: `smoke: 20 ok`, then the stand-in simulator summary. The native build alone is `gprbuild -P rainpocket.gpr` in `software/`.

Cart model (OpenSCAD 2021.01 or later):

```
cd hardware
openscad -o preview.png --imgsize=1400,900 --viewall --autocenter --camera=0,0,0,62,0,215,0 rainpocket_cart.scad
```

Previews: `preview.png`, `preview-drivetrain.png` (two-stage belt close-up), `preview-red-direct-panel.png`. Variants: `-D belt_stages=1`, `-D 'variant="red"'` (pillow-block column, oval shroud, V handlebars), `-D 'drive="direct"'` (geared motor on the auger), `-D show_panel=true`.

## Layout

- `docs/` — spec, energy, mechanics, plan, questions, web-safe checklist.
- `hardware/` — `rainpocket_cart.scad` (all dimensions are named parameters, all estimated) and preview PNGs.
- `software/src/` — Ada core (web-safe subset): `Rainpocket.Types`, `Rainpocket.Battery`, `Rainpocket.Motor_Control`.
- `software/sim/` — host simulator with a stand-in soil/motor model (not measured data).
- `software/tests/` — smoke test.

## Licences

- Software: MIT ([LICENSE](LICENSE)), © Robert Boettcher.
- Hardware design files in `hardware/`: CERN-OHL-P-2.0 ([hardware/LICENSE](hardware/LICENSE)). Chosen as the permissive default; may change to CERN-OHL-S-2.0 if Robert prefers share-alike.

## Credit

Ideas inspired by Practica Foundation's Zainer (reference design) and the zaï practice of Sahelian farmers; RainPocket is an independent reimplementation, not affiliated with or endorsed by Practica. No Practica drawings, photos or text are included; figures are cited with links. Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step, following the `ada-bot-brain` rules.
