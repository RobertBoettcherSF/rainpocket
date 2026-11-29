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

/* [Variant] */
variant      = "orange";  // ["orange":side-view production build, "red":earlier build with pillow blocks, oval shroud, V handlebars]
drive        = "belt";    // ["belt":motor at rear, belt to auger pulley, "direct":geared motor on top of auger]
show_panel   = false;     // optional cart-mounted PV panel
show_spacers = true;      // sideways spacing rods
swing_deg    = 0;         // auger swing-arm angle (0 = drilling position)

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
track        = 560;   // wheel centre-to-centre

/* [Auger column - estimated] */
auger_x        = 230;   // auger axis from front
auger_d        = 200;   // cut diameter (published: 20 cm hole)
auger_len      = 420;
auger_pulley_d = 320;   // big pulley on top of auger (photo: ~30-35 cm)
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
idler_x      = 520;
idler_d      = 120;
motor_pulley_d = 70;  // => belt ratio ~ auger_pulley_d / motor_pulley_d
motor_x      = 1180;
motor_d      = 120;   // BLDC motor can
motor_l      = 160;

/* [Battery box (replaces petrol engine) - estimated] */
batt_l = 320; batt_w = 220; batt_h = 200;
batt_x = 1040;

/* [Optional PV panel - estimated] */
panel_l = 1130; panel_w = 1000; panel_t = 35; panel_z = 1050;

belt_ratio = auger_pulley_d / motor_pulley_d;
echo(str("Estimated belt ratio = ", belt_ratio));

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

module frame() {
    color(variant == "red" ? paint : dark)
    if (variant == "red") {
        translate([0, -beam/2, beam_z - beam/2]) tube(frame_len);
        translate([axle_x - beam/2, -track/2, beam_z - beam/2]) cube([beam, track, beam]);
    } else {
        for (s = [-1, 1]) translate([0, s*rail_gap/2 - beam/2, beam_z - beam/2]) tube(frame_len);
        for (x = [0, auger_x + 200, axle_x, frame_len - beam])
            translate([x, -rail_gap/2, beam_z - beam/2]) cube([beam, rail_gap, beam]);
        translate([axle_x - 20, -track/2, beam_z - 20]) cube([40, track, 40]); // axle beam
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
    for (s = [-1, 1]) translate([axle_x, s*track/2, wheel_d/2]) wheel();
}

module handlebar() {
    color(variant == "red" ? paint : dark) {
        translate([post_x - 20, -20, beam_z]) cube([40, 40, post_h - beam_z]);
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

module drive_train() {
    if (drive == "belt") {
        color(paint) translate([idler_x, 0, pulley_z]) cylinder(d = idler_d, h = 20);
        color(dark) translate([motor_x, 0, pulley_z - motor_l/2]) cylinder(d = motor_d, h = motor_l);
        color(steel) translate([motor_x, 0, pulley_z]) cylinder(d = motor_pulley_d, h = 25);
        color([0.05, 0.05, 0.05]) for (s = [-1, 1]) hull() {
            translate([auger_x, s*auger_pulley_d/2 * 0.95, pulley_z + 10]) cube([4, 10, 12], center = true);
            translate([motor_x, s*motor_pulley_d/2, pulley_z + 10]) cube([4, 10, 12], center = true);
        }
        color(paint) translate([motor_x - 60, -60, beam_z + beam/2]) cube([120, 120, pulley_z - beam_z - beam/2 - motor_l/2]);
    }
}

module battery_box() {
    color([0.2, 0.35, 0.2]) translate([batt_x - batt_l/2, -batt_w/2, beam_z + beam/2]) cube([batt_l, batt_w, batt_h]);
    color([0.9, 0.9, 0.9]) translate([batt_x - 40, -batt_w/2 - 1, beam_z + beam/2 + batt_h - 50]) cube([80, 2, 30]); // label / handle
}

module spacers() {
    if (show_spacers) color(paint) for (s = [-1, 1]) {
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

frame(); wheels(); handlebar(); auger_column(); shroud(); drive_train(); battery_box(); spacers(); panel();
