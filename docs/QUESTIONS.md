# Open questions

For Robert's Dutch contact (who worked on the reference machine), or Practica — only if Robert decides to ask. Nobody has been contacted from this repo.

## Machine figures (all TBD in SPEC.md)

1. Total mass, and mass of engine, frame, auger head.
2. Engine model and rated power at working speed; centrifugal clutch? engine-side reduction (e.g. 2:1)? Is the spring belt tensioner the clutch? What does the horizontal rod with the black knob do?
3. Pulley diameters of both belt stages (engine, intermediate large/small, auger), belt sections and lengths.
4. Auger speed at work (rpm), measured torque or engine load, flight pitch and bit shape per soil type.
5. Frame tube sizes and wall, overall length, track width, wheel/tyre size.
6. How deep and wide do field pits really come out (spec 17–20 cm vs 11.84 cm measured)?
7. Typical working hours per day for a service provider; is 1 ha/week the real pace?
8. Main breakdowns in the field (belt, bearings, engine, frame cracks)?
9. Would they share drawings under an open licence, or prefer we stay a clean independent design?

## For Robert

10. Pack size vs carry weight (one 2 kWh pack ~16–24 kg est., or two 1 kWh packs)?
11. Target mass and prototype parts budget.
12. Target controller board (STM32 / RP2040 with an Ada runtime) or simulation only for now?
13. CERN-OHL-P (permissive, current) or CERN-OHL-S (share-alike) for hardware?
14. Guidance for the self-driving cycle: wheel encoders alone drift (slip in sand); add a row marker string, RTK-GNSS, or follow the drip lateral itself?
15. Real lateral spacing and emitter spacing on target farms; are laterals buried or on the surface (keep-out depth cap 180 mm assumed)?
16. Where is the swap point in practice (field edge, the vehicle), and who carries the 45 kg pack (two handles, two people, or a trolley)?
17. Remote stop: a wired dead-man on a lanyard, or a radio key fob (range, battery)?

## Background only (no contact planned)

- **Soil Values programme** (IFDC-led with SNV and WUR, DGIS-funded, 2024–2033) scales the original reference machine in West Africa; it ran a regional training in Burkina Faso on 24–26 June 2026 for partners from Burkina Faso, Mali, Niger, Nigeria and Togo ([IFDC, 2026-08-06](https://ifdc.org/2026/08/06/building-regional-capacity-to-scale-up-the-zainer-for-land-restoration-across-west-africa/)). Listed as context on who scales the original; RainPocket builds its prototype independently.
