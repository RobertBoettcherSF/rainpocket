# Mechanics and drivetrain

## Reference layout (from Practica field photos; all dimensions est.)

- Long, low rectangular steel frame; two pneumatic wheels roughly mid-frame.
- Petrol engine (GX-style, white tank) at the **rear**, behind the axle, on a bracket.
- **V-belt** runs forward along the frame from the engine pulley over a small intermediate pulley or idler (mid-frame) to a **large pulley (~30–35 cm est.) on top of the vertical auger** at the **front**.
- Auger drills inside a bucket-shaped **soil shroud** (~35–40 cm est.) standing on the ground; a strut ties shroud to frame. Spoil is thrown to one side (downstream, P1).
- Vertical handlebar post at the very front, just behind the auger; the operator stands there and pulls down / leans on it to feed the auger.
- Sideways spacing rods and a ground stake mark the next pit.

## Drivetrain

- Main reduction: belt, auger pulley / engine pulley. With an engine pulley of ~6–10 cm (est.) and ~30–35 cm on the auger the belt ratio is **~3:1 to ~6:1 (est.)**.
- Any further reduction (centrifugal clutch, engine-side gearbox, the intermediate pulley as a jackshaft) is **unknown** — see QUESTIONS.md.
- Auger speed, torque, flight pitch and bit shape: **unknown**. The red prototype photo shows what looks like a short flat blade at the shaft end rather than a long helical flight (est., from one photo).

## Electric options

1. **Keep the belt (default).** Bolt a 48 V brushless motor where the engine sat, keep standard V-belt and pulleys. Pros: belt slip protects against stones, parts are standard and familiar to local mechanics, ratio is easy to change. Cons: belt losses (a few %), tensioning. The OpenSCAD default (`drive="belt"`) and the simulator (belt ratio 6:1, est.) use this.
2. **Direct geared motor on the auger** (`drive="direct"`). Pros: fewer parts, motor torque sensing is direct. Cons: heavier head at the front, the gearbox must take shock loads, needs a mechanical torque limiter or clutch, less standard to repair.

Either way the controller limits current and reverses on stall (`software/src/rainpocket-motor_control.ads`).

## Weight levers (to quantify once the reference mass is known)

Engine + fuel out; motor and pack in (pack removable for charging); frame tube wall as a parameter (`beam_wall`); shorter frame if the battery sits closer to the axle; panel stays at the station.

## Reference design evolution

From Practica's public photos (links only; nothing copied into this repo):

1. **Gen 1** — [Hero-1](https://www.practica.org/wp-content/uploads/Hero-1.png): red frame, splayed handlebars, red GX-style engine at the rear over two wire-spoke pneumatic wheels, belt to the front auger, round drum-shaped black shroud, vertical depth/spacing marker rod mid-frame.
2. **Gen 2** — [Zainer-7](https://www.practica.org/wp-content/uploads/Zainer-7.jpg): red square-tube frame, V-shaped splayed handlebars, engine at the rear over the wheels, auger shaft in a vertical column with two pillow-block bearings under a top pulley, oval black shroud open at the rear. OpenSCAD: `variant="red"`.
3. **Gen 3** — orange belt-drive cart for the 2024+ season (Practica field photos and [fact sheet](https://www.practica.org/wp-content/uploads/Zainer-brochure_EN.pdf)): long low frame, large orange auger pulley, orange bucket shroud, handlebar post at the front, spacing rods. OpenSCAD default `variant="orange"`.
