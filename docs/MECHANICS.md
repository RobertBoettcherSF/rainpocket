# Mechanics and drivetrain

## Reference layout (from Practica and IFDC photos; all dimensions est.)

- Long, low frame of channel/square steel; two pneumatic orange-rim wheels on stub axles roughly mid-frame.
- Petrol engine (GX-style, white tank) at the **rear**, behind the axle; an orange T-handle/stand behind it.
- **Two-stage V-belt drive** (clearest in the [IFDC drivetrain photo](https://ifdc.org/wp-content/uploads/2026/06/Photo-02-IDR-768x512.jpg)): a long belt runs forward along the frame to an intermediate shaft near the front; a second, short belt drives the **large orange pulley (~30 cm est.) on top of the vertical auger** at the front.
- A spring belt tensioner / belt-clutch with a lever rod, and a horizontal rod with a black knob (purpose TBD: clutch, depth stop or parking).
- Auger drills inside an open-sided bucket-shaped **soil shroud** (~35–40 cm est.) standing on the ground; a strut ties shroud to frame. Spoil is thrown to one side (downstream, P1).
- Vertical handlebar post at the very front, just behind the auger; the operator stands there and pulls down / leans on it to feed the auger.
- Sideways spacing rods and a ground stake mark the next pit.

## Drivetrain

All pulley sizes are read from photos (**est.**):

| Stage | Driver | Driven | Ratio (est.) |
| --- | --- | --- | --- |
| 1: engine → intermediate shaft | engine output pulley ~6–8 cm | black intermediate pulley ~15–18 cm | ~2–2.5:1 |
| 2: intermediate shaft → auger | small pulley on the same shaft (~8–10 cm) | orange auger pulley ~30 cm | ~3–4:1 |
| **Belts overall** | | | **~6–10:1** |

Backing out what else must be there: a GX-class 5 hp engine typically works at roughly 3,000–3,600 rpm (**est.**, engine model TBD). For an auger speed of **150–300 rpm** (our target, **est.**; cordless augers run 150–210 rpm (EGO) and 0–350 rpm (Makita, low gear)) the overall ratio would have to be ~10–24:1. Belts alone give ~6–10:1, so either

- the engine carries a further **~1.2–4:1 reduction**, for example a 2:1 reduction unit with a centrifugal clutch, which some GX-style engines have (**unconfirmed**), or
- the auger simply runs faster, ~300–600 rpm (**unconfirmed**).

The belt tensioner may itself be the clutch (slack belt = auger stops). All of this is in QUESTIONS.md.

The red prototype photo shows what looks like a short flat blade at the shaft end rather than a long helical flight (est., from one photo).

**Electric version:** a 48 V brushless motor at ~2,500 rpm no-load (Kv ~50 rpm/V, est.) through the reference's ~8:1 belts gives ~290 rpm at the auger, so no extra gearbox is needed. The simulator uses belt ratio 8:1 and Kv 50 (stand-in values); the OpenSCAD gen-3 layout uses 70 → 165 mm and 80 → 300 mm pulleys (≈ 2.36 × 3.75 ≈ 8.8:1) with a spring tensioner and a lever rod to the handlebar.

## Wheel load sizing

Rule of thumb used for caster and wheel sizing: **load per wheel = (machine + payload) / number of wheels × 1.3 safety factor**.

| Case | Mass (est.) | Per wheel (2 wheels, × 1.3) |
| --- | --- | --- |
| Light cart + battery | 50 kg + 30 kg | ~52 kg |
| Heavy cart + battery | 75 kg + 30 kg | ~68 kg |

Cart mass is **est.** (reference mass TBD); ~30 kg battery is a high-side guess for 2–3 kWh LiFePO4. At ~50–70 kg per wheel, standard 13–16 inch pneumatic wheelbarrow wheels are adequate; check the load rating marked on the tyre or rim. The operator leaning on the handlebar while drilling adds load mostly at the front (shroud on the ground), not on the wheels.

## Electric options

1. **Keep the belts (default).** Bolt a 48 V brushless motor where the engine sat, keep the two standard V-belt stages and pulleys. Pros: belt slip protects against stones, parts are standard and familiar to local mechanics, ratio is easy to change. Cons: belt losses (a few %), tensioning. The OpenSCAD default (`drive="belt"`, `belt_stages=2`) and the simulator (belt ratio 8:1, est.) use this.
2. **Direct geared motor on the auger** (`drive="direct"`). Pros: fewer parts, motor torque sensing is direct. Cons: heavier head at the front, the gearbox must take shock loads, needs a mechanical torque limiter or clutch, less standard to repair.

Either way the controller limits current and reverses on stall (`software/src/rainpocket-motor_control.ads`).

## Weight levers (to quantify once the reference mass is known)

Engine + fuel out; motor and pack in (pack removable for charging); frame tube wall as a parameter (`beam_wall`); shorter frame if the battery sits closer to the axle; panel stays at the station.

## v0.2 self-driving layout (estimates)

- **Drive**: two 48 V hub motors in the wheels (differential steering for row turns); wheel encoders count distance to the next pit. Cruise 0.6 m/s, slow approach 0.15 m/s for the last 10 cm.
- **Lift**: a linear actuator (24 V via DC-DC, est.) on a post on the inboard rail, **230 mm beside the auger axis** (v0.3: outside the 380 mm shroud, clear of the cutter path); its rod pushes a yoke on the shaft-top bearing cap (~120 W while moving). The manual seesaw stays as the fallback when the actuator fails.
- **Outrigger rail** (v0.3): a side rail at the auger line from the auger column to the rear cross member carries the column, both belt stages and the auger motor, so nothing overhangs.
- **Controller and sensors**: sealed box behind the handlebar, wheel encoders, front bumper bar (switches) covering the frame and the shroud, stop-radio antenna.
- **Align step** (v0.3): after stopping, the controller measures the encoder error (stand-in 0–20 mm) and jogs the auger carriage before lowering; a **ready check** (auger up, rpm 0) runs before the wheels move.
- **Track width** = drip lateral spacing (0.8–1.5 m, `lateral_spacing` in the cart model): the cart straddles one lateral and drills beside it at `pit_offset` (350 mm) on an outrigger; pipes are keep-out zones (clearance 100 mm, depth cap 180 mm).
- **Battery tray**: one 48 V swap pack on rails, or a 2 × 2 tray for four 12 V car batteries.

## Video calibration (Robert's field video of the reference machine; observations, not measurements)

- Drilling takes **1.5–2 s** per pit; the full cycle about **3.5–4 s**. The simulator's self-driving cycle is slower (~5.1 s per pit at ~700 pits/h) because of the slow approach and the settle pause; tune after field tests.
- Peak load about **2.2 kW** (used as the simulator's motor power limit).
- The operator tips the machine on the **seesaw** to put the auger down, then drills.
- A **second person pulls a rope** at the front to help move the cart — unsafe near a spinning auger. Self-driving removes that job.
- **Spoil is thrown 360°** around the pit; **dust and engine noise** are heavy.

## Safety notes

- Nobody within reach of the auger while it turns; the rope helper is designed out. The operator supervises from beside the cart with a **STOP button / dead-man** (latched: the machine only resumes after Reset).
- Bumper or obstacle sensor: the machine stops and waits; it carries on 2 s after the obstacle is gone.
- Stall (stone): reverse, retry, shift the pit 10 cm, then refuse the pit; never silent.
- Stone throw: danger ring around the auger, skirt on the shroud, supervisor tag interlock (v0.4 simulation).
- Slopes: tip-over margin checked before each pit; slow or refuse below the thresholds.
- Shroud around the auger to keep the 360° spoil low; dust masks and ear protection still advised (electric is quieter, but the auger and soil are not).
- Drip lines: refuse a pit rather than drill near a pipe.

## v0.4 stability, stones and throw zone (estimates)

- Support: two wheels on the axle (track 0.6 m, or the lateral spacing with drip) and a rear caster 0.62 m behind; auger 0.85 m ahead of the axle. CoG from column 15 kg (height rises with the lift), lift + outrigger 8 kg, auger motor 8 kg, chassis 64 kg, pack (45 kg LFP / 64 kg lead-acid). Static margin = shortest distance from the slope-shifted CoG to the support triangle; reserve = margin / CoG height. Thresholds 210 / 140 / 90 ‰ warn / slow / refuse.
- Stones: a stone ≥ 80 mm does not come out of a Ø200 mm pit; after two reversals the pit moves 100 mm, then is skipped. Smaller stones are lifted out by the flight and can be thrown.
- Throw: tip speed v = ω r = 3.0 m/s at 290 rpm (r = 0.1 m); ballistic range v²/g ≈ 0.9 m at 45° (1.04 m at 320 rpm). Danger zone 1.35 m without skirt; with the rubber skirt 0.60 m (it holds ~75 %, the rest leaves at half speed). The supervisor wears a position tag; the controller refuses to spin the auger while the tag is inside the zone (interlock, resumes 1 s after the zone is clear).
- Bumper: bolted to the chassis — cross beam on the frame cross member behind the auger, side stays at ±(auger offset + shroud radius + 50 mm), braces from the rail fronts, drop plates and gussets; bar 550 mm ahead of the auger axis. Clearance self-test still passes.
- Lift actuator stroke raised to 500 mm (150 mm lift + up to 150 mm ground gap + 180 mm depth).

## Reference design evolution

From Practica's public photos (links only; nothing copied into this repo):

1. **Gen 1** — [Hero-1](https://www.practica.org/wp-content/uploads/Hero-1.png): red frame, splayed handlebars, red GX-style engine at the rear over two wire-spoke pneumatic wheels, belt to the front auger, round drum-shaped black shroud, vertical depth/spacing marker rod mid-frame.
2. **Gen 2** — [Zainer-7](https://www.practica.org/wp-content/uploads/Zainer-7.jpg): red square-tube frame, V-shaped splayed handlebars, engine at the rear over the wheels, auger shaft in a vertical column with two pillow-block bearings under a top pulley, oval black shroud open at the rear. OpenSCAD: `variant="red"`.
3. **Gen 3** — orange belt-drive cart for the 2024+ season (Practica field photos and [fact sheet](https://www.practica.org/wp-content/uploads/Zainer-brochure_EN.pdf)): long low frame, large orange auger pulley, orange bucket shroud, handlebar post at the front, spacing rods, two-stage belt drive (best seen in the [IFDC drivetrain photo](https://ifdc.org/wp-content/uploads/2026/06/Photo-02-IDR-768x512.jpg)). OpenSCAD default `variant="orange"`.
