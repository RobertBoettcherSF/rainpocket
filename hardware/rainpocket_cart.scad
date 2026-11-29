// RainPocket cart -- first parametric layout model (OpenSCAD 2021.01+).
// Licence: CERN-OHL-P-2.0 (see hardware/LICENSE).
//
// EVERY dimension below is an ESTIMATE read from reference photos of Practica's
// Zainer (reference design) -- none is a measured or published figure. Replace
// with measurements (docs/QUESTIONS.md). Units: mm. Origin: ground under the
// front (operator) end of the frame; +X runs rearwards, +Z up, Y across.
//
// Render a preview:
//   openscad -o preview.png --imgsize=1200,800 --viewall --autocenter rainpocket_cart.scad
// v0.3: `part` selects one part (STL export for the web viewer, tools/gen_parts.py);
// `view` makes a 2D projection for the blueprints (tools/blueprints.py).

/* [Output] */
part = "all";   // ["all", "frame", "auger", "belt", "auger_motor", "drive_motors", "wheels", "lift", "battery", "controller", "bumper", "outrigger", "drip"]
view = "3d";    // ["3d", "top", "side", "front"]
side = 0;       // [-1, 0, 1] wheels / hub motors: 0 = both, -1 or 1 = one side (web viewer explode)

/* [Variant] */
variant      = "orange";  // ["orange":side-view production build, "red":earlier build with pillow blocks, oval shroud, V handlebars]
drive        = "belt";    // ["belt":motor at rear, belt to auger pulley, "direct":geared motor on top of auger]
show_panel   = false;     // optional cart-mounted PV panel
show_spacers = true;      // sideways spacing rods
swing_deg    = 0;         // auger swing-arm angle (0 = drilling position)

// ---- v0.2 self-driving build (set autonomy = false for the v0.1 pushed cart) ----
autonomy     = true;      // hub-motor wheels + electric lift actuator (manual seesaw kept as fallback)
lateral_spacing = 1000;   // [800:1500] drip lateral spacing = wheel track: the cart straddles one lateral
show_drip    = true;      // draw the drip lateral the cart straddles (pits drilled beside it)
pit_offset   = 350;       // auger centre to lateral (clearance 100 mm + pit radius + margin)
battery      = "lfp";     // ["lfp":one 48 V LiFePO4 swap pack, "car4":4 x 12 V car batteries in series]
hub_d        = 180;       // hub-motor can diameter (inside the rim)

/* [Frame - estimated] */
frame_len    = 1350;  // overall beam length
beam         = 50;    // square tube size
beam_wall    = 3;     // tube wall (weight study parameter)
beam_z       = 230;   // beam centre height above ground
rail_gap     = 260;   // gap between the two rails (orange build); red build uses one spine

/* [Wheels - estimated] */
wheel_d      = 400;   // pneumatic tyre outside diameter
wheel_w      = 95;
rim_d        = 220;
axle_x       = 820;   // axle position from front
track        = autonomy ? lateral_spacing : 560;   // wheel centre-to-centre (v0.2: = lateral spacing)

/* [Auger column - estimated] */
auger_x        = 230;   // auger axis from front
auger_d        = 200;   // cut diameter (published: 20 cm hole)
auger_len      = 420;
auger_pulley_d = 300;   // big pulley on top of auger (photos: ~30 cm)
pulley_z       = 420;   // pulley height above ground
swing_pivot_x  = 420;   // swing-arm pivot on frame

/* [Soil shroud - estimated] */
cone_top_d   = 380;
cone_bot_d   = 320;
cone_h       = 200;
oval_len     = 520;   // red variant oval shroud
oval_w       = 340;

/* [Handlebar - estimated] */
post_x       = 60;
post_h       = 900;
bar_w        = 520;
v_spread     = 700;   // red variant V-handlebar tip spread

/* [Drive - estimated] */
// Gen 3 reference (IFDC photo, see docs/MECHANICS.md): two-stage V-belt reduction.
// Stage 1: motor/engine pulley at the rear -> large intermediate pulley at the front.
// Stage 2: small pulley on the same intermediate shaft -> auger pulley.
belt_stages     = 2;     // [1, 2]  1 = single belt (gen 1/2 style)
motor_pulley_d  = 70;    // rear output pulley (~6-8 cm)
inter_x         = 470;   // intermediate shaft position from front
inter_big_d     = 165;   // intermediate large pulley (~15-18 cm)
inter_small_d   = 80;    // intermediate small pulley, drives the auger belt
belt1_z         = 290;   // stage-1 belt height (runs just above the frame)
tensioner_x     = 760;   // spring tensioner / belt-clutch roller on stage 1
tensioner_d     = 50;
motor_x         = 1250;
motor_d         = 120;   // BLDC motor can
motor_l         = 160;

/* [Battery box (replaces petrol engine) - estimated] */
batt_l = 320; batt_w = 220; batt_h = 200;
batt_x = 950;

/* [Optional PV panel - estimated] */
panel_l = 1130; panel_w = 1000; panel_t = 35; panel_z = 1050;

stage1_ratio = belt_stages == 2 ? inter_big_d / motor_pulley_d : 1;
stage2_ratio = belt_stages == 2 ? auger_pulley_d / inter_small_d : auger_pulley_d / motor_pulley_d;
belt_ratio   = stage1_ratio * stage2_ratio;
echo(str("Estimated belt ratio = ", stage1_ratio, " x ", stage2_ratio, " = ", belt_ratio));

orange = [0.95, 0.45, 0.10];
red    = [0.75, 0.12, 0.10];
dark   = [0.18, 0.18, 0.20];
steel  = [0.65, 0.66, 0.68];
paint  = variant == "red" ? red : orange;

$fn = 48;

module tube(len) { // square tube along +X
    difference() {
        cube([len, beam, beam]);
        translate([-1, beam_wall, beam_wall]) cube([len + 2, beam - 2*beam_wall, beam - 2*beam_wall]);
    }
}

module tube_y(len, b = beam) { // square tube along +Y, same section
    difference() {
        cube([b, len, b]);
        translate([beam_wall, -1, beam_wall]) cube([b - 2*beam_wall, len + 2, b - 2*beam_wall]);
    }
}
module tube_z(len, b = 40) { // square tube along +Z
    difference() {
        cube([b, b, len]);
        translate([beam_wall, beam_wall, -1]) cube([b - 2*beam_wall, b - 2*beam_wall, len + 2]);
    }
}

module frame() {
    color(variant == "red" ? paint : dark)
    if (variant == "red") {
        translate([0, -beam/2, beam_z - beam/2]) tube(frame_len);
        translate([axle_x - beam/2, -track/2, beam_z - beam/2]) cube([beam, track, beam]);
    } else {
        for (s = [-1, 1]) translate([0, s*rail_gap/2 - beam/2, beam_z - beam/2]) tube(frame_len);
        for (x = [0, auger_x + 200, axle_x, frame_len - beam])
            translate([x, -rail_gap/2, beam_z - beam/2]) tube_y(rail_gap);
        translate([axle_x - 20, -track/2, beam_z - 20]) tube_y(track, 40); // axle beam
    }
}

module wheel() {
    rotate([90, 0, 0]) {
        color(dark) difference() {
            cylinder(d = wheel_d, h = wheel_w, center = true);
            cylinder(d = rim_d - 10, h = wheel_w + 2, center = true);
        }
        color(variant == "red" ? [0.1, 0.5, 0.5] : orange) cylinder(d = rim_d, h = wheel_w - 20, center = true);
    }
}

module wheels() {
    for (s = side == 0 ? [-1, 1] : [side]) translate([axle_x, s*track/2, wheel_d/2]) {
        wheel();
    }
}

module hub_motors() { // 48 V hub motors inside the rims, one per wheel
    if (autonomy) for (s = side == 0 ? [-1, 1] : [side]) translate([axle_x, s*track/2, wheel_d/2])
        color([0.25, 0.25, 0.28]) rotate([90, 0, 0]) cylinder(d = hub_d, h = wheel_w + 10, center = true);
}

auger_y = (autonomy && show_drip) ? pit_offset : 0; // auger column sits beside the lateral

// v0.3: the lift actuator stands BESIDE the auger column (inboard, on the rail),
// clear of the cutter and shroud; a yoke on the shaft top cap carries the auger.
lift_side   = 230;                  // actuator axis to auger axis (> shroud radius)
lift_y      = auger_y - lift_side;  // across position of the actuator
yoke_z      = pulley_z + 45;        // yoke height (auger in drilling position)
module lift_actuator() { // 48 V linear actuator, rod down (seesaw kept for manual use)
    if (autonomy) {
        color(paint) translate([auger_x - 20, lift_y - 20, beam_z + beam/2]) cube([40, 40, 720]); // post on the rail
        color(dark) translate([auger_x, lift_y + 45, yoke_z + 120]) cylinder(d = 50, h = 330);  // actuator body
        color(steel) translate([auger_x, lift_y + 45, yoke_z]) cylinder(d = 22, h = 125);       // rod
        color(steel) hull() { // yoke from the rod end to the bearing cap on the shaft top
            translate([auger_x, lift_y + 45, yoke_z]) cylinder(d = 30, h = 12);
            translate([auger_x, auger_y, yoke_z]) cylinder(d = 40, h = 12);
        }
        color(dark) translate([auger_x, auger_y, pulley_z + 25]) cylinder(d = 45, h = 32); // bearing cap
    }
}

module controller() { // sealed controller box, wheel encoders, stop-radio antenna (bumper: see bumper())
    if (autonomy) {
        color([0.15, 0.2, 0.3]) translate([post_x + 60, -110, beam_z + beam/2]) cube([200, 220, 110]);
        color([0.9, 0.75, 0.1]) translate([post_x + 160, 0, beam_z + beam/2 + 110]) cylinder(d = 30, h = 25); // status light
        color(dark) translate([post_x + 230, 80, beam_z + beam/2 + 110]) cylinder(d = 8, h = 260);       // antenna
        color([0.2, 0.6, 0.3]) for (s = [-1, 1]) translate([axle_x, s*(track/2 - wheel_w/2 - 30), wheel_d/2]) rotate([90, 0, 0]) cylinder(d = 70, h = 20, center = true); // encoders
    }
}

// v0.4 bumper, bolted to the CHASSIS: a cross beam on the frame (on the cross member behind the auger),
// two side stays outside the shroud on both sides (symmetric), diagonal braces from the rail fronts,
// drop plates and gussets down to the bar. Bar 550 mm ahead of the auger axis, switches behind it.
// Nothing enters the auger swept volume (Ø200 cutter, shroud Ø cone_top_d): stays sit 50 mm outside the shroud.
bump_ahead  = 550;                                   // bar ahead of the auger axis
bump_x      = auger_x - bump_ahead;                  // bar front face (x from the frame front)
bump_beam_x = auger_x + 200;                         // cross beam on the existing frame cross member
stay_y      = abs(auger_y) + cone_top_d/2 + 50;      // side stays, both sides
bumper_piece = "all";   // ["all", "bar", "brackets"] (the viewer colours bar and brackets separately)
module bumper() {
    if (autonomy) {
        if (bumper_piece != "brackets") color([0.95, 0.76, 0.0]) translate([bump_x, -stay_y - 60, 110]) cube([40, 2*stay_y + 120, 70]);          // bar (yellow)
        if (bumper_piece != "bar") color(dark) {
            translate([bump_beam_x, -stay_y - 20, beam_z + beam/2]) cube([beam, 2*stay_y + 40, 40]);           // cross beam on top of the frame
            for (s = [-1, 1]) {
                translate([bump_x + 40, s*stay_y - 20, beam_z + beam/2]) cube([bump_beam_x - bump_x - 40 + beam, 40, 40]); // side stay
                translate([bump_x + 40, s*stay_y - 20, 110]) cube([30, 40, beam_z + beam/2 + 40 - 110]);       // drop plate to the bar
                hull() {                                                                                       // gusset stay / drop
                    translate([bump_x + 70, s*stay_y - 4, beam_z + beam/2 - 1]) cube([1, 8, 1]);
                    translate([bump_x + 70, s*stay_y - 4, beam_z + beam/2 - 110]) cube([1, 8, 1]);
                    translate([bump_x + 180, s*stay_y - 4, beam_z + beam/2 - 1]) cube([1, 8, 1]);
                }
                hull() {                                                                                       // diagonal brace: rail front -> stay
                    translate([0, s*rail_gap/2 - 15, beam_z + beam/2]) cube([30, 30, 30]);
                    translate([bump_x + 160, s*stay_y - 15, beam_z + beam/2 + 5]) cube([30, 30, 30]);
                }
                translate([bump_beam_x - 10, s*stay_y - 35, beam_z + beam/2 - 10]) cube([beam + 20, 70, 10]);  // clamp plate
            }
        }
    }
}

module outrigger() { // side rail at the auger line + two cross members: carries the offset auger column, belts and motor
    if (auger_y > 0) color(dark) {
        translate([auger_x + 120, auger_y - beam/2, beam_z - beam/2]) tube(frame_len - auger_x - 120);
        for (x = [auger_x + 120, frame_len - beam])
            translate([x, -rail_gap/2, beam_z - beam/2]) tube_y(rail_gap/2 + auger_y + beam/2);
    }
}

module drip_lateral() {
    if (autonomy && show_drip) {
        color([0.05, 0.05, 0.05]) translate([-600, 0, 8]) rotate([0, 90, 0]) cylinder(d = 16, h = frame_len + 1400);
        color([0.1, 0.5, 0.9]) for (x = [-600 : 300 : frame_len + 800]) translate([x, 0, 8]) sphere(d = 22); // emitters
        color([0.35, 0.22, 0.12]) for (x = [auger_x - 1400, auger_x - 700]) translate([x, auger_y, -1]) cylinder(d = auger_d, h = 3); // next pits on the grid, beside the lateral
    }
}

module handlebar() {
    color(variant == "red" ? paint : dark) {
        translate([post_x - 20, -20, beam_z]) tube_z(post_h - beam_z);
        if (variant == "red") {
            for (s = [-1, 1]) hull() {
                translate([post_x, 0, post_h - 300]) sphere(d = 40);
                translate([post_x - 150, s*v_spread/2, post_h]) sphere(d = 40);
            }
        } else {
            translate([post_x, 0, post_h]) rotate([90, 0, 0]) cylinder(d = 28, h = bar_w, center = true);
        }
    }
    color([0.1, 0.1, 0.1]) for (s = [-1, 1])
        translate([post_x - (variant == "red" ? 150 : 0), s*(variant == "red" ? v_spread/2 : bar_w/2), post_h])
            rotate([90, 0, 0]) cylinder(d = 34, h = 120, center = true);
}

module pillow_block(z) {
    color([0.15, 0.3, 0.8]) translate([auger_x, 0, z]) difference() {
        cube([90, 160, 45], center = true);
        cylinder(d = 30, h = 60, center = true);
    }
}

module auger_column() {
    translate([swing_pivot_x, 0, beam_z]) rotate([0, -swing_deg, 0]) translate([-swing_pivot_x, 0, -beam_z]) {
        // swing arm from pivot to auger head
        color(paint) translate([auger_x, -25, beam_z + 30]) cube([swing_pivot_x - auger_x, 50, 30]);
        // shaft
        color(steel) translate([auger_x, 0, pulley_z - auger_len]) cylinder(d = 30, h = auger_len + 60);
        // cutter: flighting stand-in (one turn) + tip
        color(steel) translate([auger_x, 0, max(pulley_z - auger_len, 10)])
            linear_extrude(height = 120, twist = 360, slices = 40)
                translate([-auger_d/2, -4]) square([auger_d, 8]);
        if (drive == "belt")
            color(paint) translate([auger_x, 0, pulley_z]) cylinder(d = auger_pulley_d, h = 25);
        else
            color(dark) translate([auger_x, 0, pulley_z]) cylinder(d = motor_d, h = motor_l + 60); // geared motor on top
        if (variant == "red") { pillow_block(pulley_z - 30); pillow_block(pulley_z - 180); }
        else color(paint) translate([auger_x, 0, pulley_z - 90]) cylinder(d = 70, h = 90); // bearing housing
    }
}

module shroud() {
    if (variant == "red") {
        color([0.08, 0.08, 0.08]) translate([auger_x + 60, 0, 0]) difference() {
            scale([oval_len/oval_w, 1, 1]) cylinder(d = oval_w, h = cone_h);
            translate([0, 0, -1]) scale([oval_len/oval_w, 1, 1]) cylinder(d = oval_w - 8, h = cone_h + 2);
            translate([oval_len/4, -oval_w, -1]) cube([oval_len, 2*oval_w, cone_h + 2]); // open at rear
        }
    } else {
        color(orange) translate([auger_x, 0, 0]) difference() {
            cylinder(d1 = cone_bot_d, d2 = cone_top_d, h = cone_h);
            translate([0, 0, -1]) cylinder(d1 = cone_bot_d - 8, d2 = cone_top_d - 8, h = cone_h + 2);
        }
        color(orange) hull() { // strut tying cone to frame
            translate([auger_x + cone_top_d/2, 0, cone_h - 30]) sphere(d = 25);
            translate([axle_x - 100, 0, beam_z - beam/2]) sphere(d = 25);
        }
    }
}

module belt(x1, d1, x2, d2, z) { // flat stand-in for a V-belt run between two pulleys
    color([0.05, 0.05, 0.05]) for (k = [-1, 1]) hull() {
        translate([x1, k*d1/2, z]) cube([4, 8, 10], center = true);
        translate([x2, k*d2/2, z]) cube([4, 8, 10], center = true);
    }
}

module pulley(x, d, z, c) { color(c) translate([x, 0, z - 10]) cylinder(d = d, h = 20); }

module drive_train() {
    if (drive == "belt") {
        // motor on a rear bracket, shaft down, output pulley at belt1_z (or pulley_z for 1 stage)
        out_z = belt_stages == 2 ? belt1_z : pulley_z;
        if (belt_stages == 2) {
            // intermediate double pulley on a vertical shaft
            color(steel) translate([inter_x, 0, belt1_z - 20]) cylinder(d = 25, h = pulley_z - belt1_z + 40);
            pulley(inter_x, inter_big_d, belt1_z, dark);
            pulley(inter_x, inter_small_d, pulley_z, dark);
            belt(inter_x, inter_big_d, motor_x, motor_pulley_d, belt1_z);
            belt(auger_x, auger_pulley_d * 0.95, inter_x, inter_small_d, pulley_z);
            // spring tensioner / belt clutch: roller on an arm, lever rod to the handlebar
            color(steel) translate([tensioner_x, inter_big_d/2 + tensioner_d/2 - 5, belt1_z - 12]) cylinder(d = tensioner_d, h = 24);
            color(paint) hull() {
                translate([tensioner_x, inter_big_d/2 + tensioner_d/2 - 5, belt1_z - 20]) cylinder(d = 15, h = 6);
                translate([tensioner_x + 120, rail_gap/2, belt1_z - 20]) cylinder(d = 15, h = 6);
            }
            // manual build only: lever rod forward to the operator. On the self-driving build the clutch is
            // spring-engaged and the rod would cross over the auger column (it is offset by pit_offset), so it is omitted.
            if (!autonomy) color(steel) hull() {
                translate([tensioner_x, inter_big_d/2 + tensioner_d/2 - 5, belt1_z - 30]) sphere(d = 10);
                translate([post_x + 20, 60 - auger_y, post_h - 150]) sphere(d = 10);
            }
            color([0.6, 0.6, 0.2]) for (i = [0:5]) // spring stand-in
                translate([tensioner_x + 20 + i*14, rail_gap/2 - 20, belt1_z - 20]) rotate([0, 90, 0]) cylinder(d = 14, h = 6);
        } else {
            belt(auger_x, auger_pulley_d * 0.95, motor_x, motor_pulley_d, pulley_z);
        }
    }
}

module auger_motor() { // 48 V BLDC auger motor on a rear bracket, shaft down, output pulley
    out_z = belt_stages == 2 ? belt1_z : pulley_z;
    if (drive == "belt") {
        color(dark) translate([motor_x, 0, out_z + 20]) cylinder(d = motor_d, h = motor_l);
        color(steel) translate([motor_x, 0, out_z - 10]) cylinder(d = motor_pulley_d, h = 20);
        color(paint) translate([motor_x - 70, -70, beam_z + beam/2]) cube([140, 20, out_z + 20 - beam_z - beam/2]);
    }
}

batt_z = (drive == "belt" && belt_stages == 2) ? belt1_z + 25 : beam_z + beam/2; // shelf above stage-1 belt
module battery_box() {
    color(paint) for (x = [-1, 1]) translate([batt_x + x*(batt_l/2 - 15) - 15, -batt_w/2, beam_z + beam/2]) cube([30, batt_w, batt_z - beam_z - beam/2]);
    if (autonomy && battery == "car4") { // tray with 4 x 12 V 60 Ah car batteries (2 x 2), ~64 kg
        color(steel) translate([batt_x - 260, -200, batt_z]) cube([520, 400, 8]);
        color([0.15, 0.15, 0.15]) for (i = [0, 1], j = [0, 1]) translate([batt_x - 250 + i*255, -190 + j*195, batt_z + 8]) cube([240, 175, 190]);
    } else if (autonomy) { // one 48 V 100 Ah LiFePO4 swap pack on rails, ~45 kg, two handles
        color(steel) translate([batt_x - 230, -180, batt_z]) cube([460, 360, 8]);
        color([0.2, 0.35, 0.2]) translate([batt_x - 220, -165, batt_z + 8]) cube([440, 330, 210]);
        color(steel) for (x = [-1, 1]) translate([batt_x + x*150 - 10, -60, batt_z + 218]) cube([20, 120, 30]);
    } else
    color([0.2, 0.35, 0.2]) translate([batt_x - batt_l/2, -batt_w/2, batt_z]) cube([batt_l, batt_w, batt_h]);
    color([0.9, 0.9, 0.9]) translate([batt_x - 40, -batt_w/2 - 1, batt_z + batt_h - 50]) cube([80, 2, 30]); // label / handle
}

module spacers() {
    if (show_spacers && !autonomy) color(paint) for (s = [-1, 1]) {
        translate([auger_x + 40, s*(rail_gap/2 + beam/2), beam_z]) rotate([s*-90, 0, 0]) cylinder(d = 10, h = 600);
        translate([auger_x + 40, s*(rail_gap/2 + beam/2 + 600), 0]) cylinder(d = 10, h = beam_z);
    }
}

module panel() {
    if (show_panel) {
        color([0.1, 0.15, 0.35]) translate([axle_x - panel_l/2, -panel_w/2, panel_z]) cube([panel_l, panel_w, panel_t]);
        color(steel) for (x = [-1, 1], y = [-1, 1])
            translate([axle_x + x*(panel_l/2 - 80), y*(rail_gap/2), beam_z]) cylinder(d = 25, h = panel_z - beam_z);
    }
}

module rear_stand() {
    if (variant == "orange") color(orange) {
        translate([frame_len - 10, -15, 40]) cube([180, 30, 30]);
        translate([frame_len + 160, -150, 40]) cube([30, 300, 30]);
        translate([frame_len - 10, -15, 40]) cube([30, 30, beam_z - 40]);
    }
}

module pick(id) { if (part == "all" || part == id) children(); }

module assembly() {
    pick("frame") { frame(); rear_stand(); handlebar(); spacers(); panel(); }
    pick("wheels") wheels();
    pick("drive_motors") hub_motors();
    pick("battery") battery_box();
    pick("auger") translate([0, auger_y, 0]) { auger_column(); shroud(); }
    pick("belt") translate([0, auger_y, 0]) drive_train();
    pick("auger_motor") translate([0, auger_y, 0]) auger_motor();
    pick("outrigger") outrigger();
    pick("lift") lift_actuator();
    pick("controller") controller();
    pick("bumper") bumper();
    if (view == "3d") pick("drip") drip_lateral();
}

// Derived dimensions for the blueprint and parts tools (parsed from the console).
echo(str("RPDIM frame_len=", frame_len, " track=", track, " wheel_d=", wheel_d, " wheel_w=", wheel_w,
         " axle_x=", axle_x, " auger_x=", auger_x, " auger_y=", auger_y, " auger_d=", auger_d,
         " auger_pulley_d=", auger_pulley_d, " inter_x=", inter_x, " inter_big_d=", inter_big_d,
         " inter_small_d=", inter_small_d, " motor_x=", motor_x, " motor_pulley_d=", motor_pulley_d,
         " stage1=", stage1_ratio, " stage2=", stage2_ratio, " ratio=", belt_ratio,
         " post_h=", post_h, " beam_z=", beam_z, " beam=", beam, " pulley_z=", pulley_z,
         " lift_side=", lift_side, " cone_top_d=", cone_top_d, " pit_offset=", pit_offset,
         " bump_ahead=", bump_ahead, " stay_y=", stay_y));

if (view == "top") projection() assembly();
else if (view == "side") projection() rotate([-90, 0, 0]) assembly();          // looking along +Y: X right, Z up
else if (view == "front") projection() rotate([-90, 0, 0]) rotate([0, 0, 90]) assembly(); // from the operator end: -Y right, Z up
else assembly();
