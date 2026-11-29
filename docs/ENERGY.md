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

## Per day and solar

At the published pace of 1 ha per ~5 working days (P1): **2.4–28 kWh/day**, central case (1.2 Wh, 30,000 pits) **~7.4 kWh/day**.

PV yield in Burkina Faso: ~4.6 kWh per kWp per day (Global Solar Atlas PVOUT, country-typical; check the exact site on <https://globalsolaratlas.info>). With ~15 % charger and battery losses (**est.**):

| Daily need | Station PV |
| --- | --- |
| 3 kWh | ~0.8 kWp |
| 7.4 kWh (central) | ~1.9 kWp |
| 15 kWh | ~3.8 kWp |

Cart-mounted panel: one ~400 W module (**est.** ~1.7–2 m², ~20 kg) gives ~1.6–1.8 kWh/day — ~1,300–1,500 pits/day at 1.2 Wh, a quarter of the petrol pace. Hence: **station + swappable packs** is the baseline, the cart panel is optional.

## Packs

A 1 kWh LiFePO4 pack (**est.** 8–12 kg) with ~80 % usable gives ~650 pits at 1.2 Wh, i.e. ~1.5 h at 450 pits/h. The central day (7.4 kWh) needs about 4 × 2 kWh packs rotating, or fewer packs and a slower day. Pack size versus carry weight is an open question (QUESTIONS.md).

## What would change these numbers

Measured torque and energy per pit in real crust (phase 7), auger shape and speed of the reference machine, and daily working hours of a service provider.
