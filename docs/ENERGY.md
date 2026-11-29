# Energy budget

All per-pit figures are **estimates**; no one has measured an electric auger in Sahel crust yet. Pits per hectare use the published range 15,000–30,000 (P1; S1 says "over 30,000").

## Energy per pit

| Basis | Wh per pit | How |
| --- | --- | --- |
| Makita DDG461 cordless auger: 216 Wh (2 × 18 V 6 Ah) ≈ 90 holes 200 mm × 600 mm ([leaflet](https://makita.ae/makita_cpanel/attachments/leaflets/DDG461.pdf)) | 2.4 | measured by maker, deeper hole |
| Same, scaled to a 20 × 20 cm pit (6.3 L instead of 18.8 L) | 0.8 | **est.** (linear in volume) |
| EGO EG0800E: 280 Wh ≈ 60 holes 200 mm, depth not stated ([spec](https://www.tradetools.com/ego-56v-brushless-cordless-earth-auger-skin-eg0800e)) | 4.7 | pessimistic bound |
| RainPocket stand-in simulator (`software/`, crusted-soil guess, belts 8:1, Kv 50) | 1.2 | **est.**, model not data |
| Reference timing: ~4 s per pit (T1) at ~1.5–2.5 kW shaft | 1.7–2.8 | **est.** |

## Per hectare

| Wh/pit | 15,000 pits | 30,000 pits |
| --- | --- | --- |
| 0.8 | 12 kWh | 24 kWh |
| 1.2 | 18 kWh | 37 kWh |
| 2.4 | 36 kWh | 72 kWh |
| 4.7 | 70 kWh | 141 kWh |

Petrol for comparison: 60–70 L/ha (S1) × ~8.9 kWh/L ≈ 530–620 kWh of fuel energy. At an assumed 15–20 % small-engine efficiency including idling, that is ~80–125 kWh at the shaft (**est.**). An electric drive draws nothing while the operator walks to the next pit.

## Per day

At the published pace of 1 ha per ~5 working days (P1): **2.4–28 kWh/day**, central case (1.2 Wh, 30,000 pits) **~7.4 kWh/day**.

Charging is out of scope for v0.2: the simulation assumes charged packs and counts swaps. A solar charging station is a future item (PLAN.md, 6b); its sizing waits for the pack choice and measured Wh per pit.

## Packs (v0.2 profiles in `Rainpocket.Battery`, estimates)

| Pack | Nominal | Usable | Mass | Swap time |
| --- | --- | --- | --- | --- |
| 48 V LiFePO4 100 Ah (16s) | 5.12 kWh | 4.35 kWh (85 %) | ~45 kg | ~2 min |
| 48 V LiFePO4 50 Ah | 2.56 kWh | 2.18 kWh | ~25 kg | ~1.5 min |
| 4 × 12 V 60 Ah car batteries (lead-acid, series) | 2.88 kWh | 1.44 kWh (50 % DoD) | ~64 kg | ~5 min |

The controller drives back to the swap point when the pack holds only the return trip plus a small reserve.

## Half acre in the simulator (stand-in model, **est.**)

2023 m², pit spacing 0.7 m, crusted soil, packs charged at the start, one machine. From `software/test.sh` (same numbers in the browser):

| Drip lines | Pack | Pits (refused) | Hours | kWh | Wh/pit | Swaps | Pits/h |
| --- | --- | --- | --- | --- | --- | --- | --- |
| no | LFP 100 Ah | 3,969 (0) | 6.06 | 3.88 | 0.98 | 0 | 656 |
| no | LFP 50 Ah | 3,969 (0) | 6.21 | 3.86 | 0.97 | 1 | 639 |
| no | 4 × 12 V car | 3,969 (0) | 6.49 | 3.93 | 0.99 | 2 | 612 |
| 1.0 m laterals | LFP 100 Ah | 2,790 (45) | 4.20 | 2.73 | 0.98 | 0 | 664 |
| 1.0 m laterals | LFP 50 Ah | 2,790 (45) | 4.51 | 2.73 | 0.98 | 1 | 619 |
| 1.0 m laterals | 4 × 12 V car | 2,790 (45) | 4.57 | 2.77 | 0.99 | 1 | 611 |

Split (no drip, LFP 100): drilling 3.30, driving 0.19, lift/electronics 0.39 kWh. (v0.3: includes the align and ready checks and a 95 kg machine.) With drip lines there is one pit row per lateral, so fewer pits; refused pits are the ones too close to the header pipe.

## v0.4: rough ground, stones, soil patches (stand-in, **est.**)

From `software/test.sh` (v0.4 core; flat table is the same field with stones, soil patches and RTK positioning):

| Drip lines | Pack | Pits (refused) | Hours | kWh | Swaps | Stones hit / shifted / skipped |
| --- | --- | --- | --- | --- | --- | --- |
| no | LFP 100 Ah | 3,948 (21) | 6.21 | 3.92 | 0 | 85 / 37 / 21 |
| no | LFP 50 Ah | 3,948 (21) | 6.31 | 3.90 | 1 | 85 / 37 / 21 |
| no | 4 × 12 V car | 3,949 (20) | 6.59 | 3.97 | 2 | 82 / 36 / 20 |
| 1.0 m laterals | LFP 100 Ah | 2,778 (57) | 4.28 | 2.74 | 0 | 46 / 24 / 12 |

Stress test, 20 random seeds, rough ground: drip off mean (worst) 3,942 (3,935) pits, 6.20 (6.32) h, 3.92 (4.07) kWh; drip on 2,774 (2,763) pits, 4.29 (4.32) h, 2.76 (2.85) kWh. Ground roughness barely moves energy (climb term + local soil); stones cost refused pits, not kWh. Moisture factors (est.): dry crust ×1.3 torque, wet ×0.6 crust but ×1.4 rolling resistance and ×2 wheel slip.

## What would change these numbers

Measured torque and energy per pit in real crust (phase 7), auger shape and speed of the reference machine, and daily working hours of a service provider.
