// ============================================================================
//  ZIP CHAIN ACTUATOR  -  parametric, 3D printable
//
//  Two chains that can each bend only one way are driven up through a housing
//  by a pair of geared sprockets.  As the links straighten they hook into the
//  opposite chain half a pitch out of step, so the pair leaves the housing as
//  one rigid column (a pin jointed truss).  Reverse the motor and it unzips.
//
//  HOW TO USE
//    1. Open this file in OpenSCAD and show the Customizer (Window > Customizer).
//    2. Leave "part" on "assembly" and drag "extend" to watch it zip.
//       View > Animate (FPS 20, Steps 100) with "animate" ticked runs it.
//    3. Set your sizes, read the console (Window > Console) for the bill of
//       materials and any warnings, then pick each "plate_..." part, press
//       F6 and export STL.
//
//  All dimensions are millimetres.
// ============================================================================

/* [View] */
// What to show or export
part = "assembly"; // [assembly, zip_detail, link_pair, check_fit, plate_link_A, plate_link_B, plate_links_A, plate_links_B, plate_pin, plate_pins, plate_sprocket, plate_gear, plate_pinion, plate_worm, plate_worm_wheel, plate_knob, plate_guide, plate_gearbox, plate_side_drive, plate_side_plain, plate_cover, plate_cap, plate_top, plate_magazine, plate_magazine_mirror, plate_rail, plate_enc_side, plate_enc_end, plate_enc_roof, plate_enc_corners, plate_enc_joins, plate_enc_feet, plate_sc_arm, plate_sc_arms, plate_sc_rail, plate_sc_leg, plate_sc_block, plate_sc_foot, plate_sc_bridge, plate_sc_spacers]
// Column extension, 0 = fully down, 1 = fully up
extend = 0.6; // [0:0.01:1]
// Drive "extend" from the animation clock instead (View > Animate)
animate = false;
// Hide the near side plate and the near enclosure panel so the chain path is visible
cutaway = true;
// Show a globe standing on the top plate
show_globe = true;

/* [Travel] */
// Links in EACH chain. Travel is roughly (links - 6) x pitch.
links_per_chain = 30; // [8:1:120]
// Globe diameter (display only)
globe_d = 150;

/* [Storage] */
// Where the unzipped chain goes: wound into a flat coil beside the column, or straight out along rails
storage = "coil"; // [coil, straight]

/* [Top] */
// Diameter of the round plate on top of the column. 0 sizes it in proportion to the column.
top_plate_d = 0; // [0:5:250]
// Diameter of the four mounting holes in the top plate (4.5 clears an M4 screw)
top_hole_d = 4.5; // [2:0.1:8]

/* [Enclosure] */
// Add a box that hides the housing, gearbox and coils (coiled storage only)
enclosure = true;
// Panel thickness. Print the panels, or cut them from sheet this thick.
enc_wall = 2; // [1.6:0.2:6]
// Air between the enclosure and the parts inside
enc_clear = 4; // [3:1:20]
// Which roof tile "plate_enc_roof" shows (the report says which one has the slot)
enc_tile = 0; // [0:1:23]

/* [Chain] */
// Pin to pin distance along a chain
pitch = 25; // [16:0.5:50]
// Distance between the pin lines of the two chains in the column
chain_gap = 26; // [18:0.5:60]
// Pin diameter (3 mm dowel pin, rod, or M3 screw shank)
pin_d = 3; // [1.75:0.05:6]
// How far each pin sticks out of the link on both sides (rides in the housing grooves)
pin_stick = 3; // [2:0.25:8]
// Radius of the knuckle around each pin (also the sprocket roller radius)
knuckle_r = 4.5; // [3:0.25:8]
// Thickness of the layer that carries the hook (prints on the bed). Its end round the lower pin is the bottom cheek of the joint.
t_hook = 4.5; // [3:0.25:8]
// Thickness of the centre layer (the body, and the layer the sprocket drives)
t_center = 8; // [4:0.5:14]
// Thickness of the plain outer layer. Its end round the lower pin is the top cheek of the joint, cut back underneath at 45 degrees so that it prints without support, so it has to be thick.
t_roof = 9; // [5:0.25:16]

/* [Hook] */
// Radial thickness of the hooked finger
hook_t = 3.5; // [2:0.25:6]
// Thickness of the lip the finger hooks behind, at its thin end
lip_t = 2.5; // [1.5:0.25:5]
// How far the finger reaches past the joint line of the opposite chain
hook_rise = 5; // [2:0.5:10]

/* [Drive] */
// How the motor drives the shafts: a worm gearbox (holds its position with the power off) or a plain pinion
drive = "worm"; // [worm, pinion]
// Teeth on the worm wheel. This is the reduction: one motor turn moves the wheel one tooth.
worm_teeth = 30; // [16:1:60]
// A thumb knob on the far end of the worm, outside the gearbox, to wind the column by hand with the motor off
worm_knob = true;
// Holes in the far wall of the gearbox to reach the motor's four screws: wide enough for the shaft of your driver
motor_key_hole = 11; // [4:0.5:11]
// Teeth on each chain sprocket (6 is compact, 8 runs smoother)
sprocket_teeth = 6; // [5:1:12]
// Target module (tooth size) for the two gears that sync the sprockets
gear_module = 1.5; // [1:0.25:3]
// Teeth on the motor pinion (pinion drive only)
pinion_teeth = 12; // [9:1:24]
// Width of the gears
gear_w = 8; // [5:1:16]
// Motor shaft diameter (NEMA 17 is 5)
motor_shaft_d = 5; // [3:0.1:8]
// Flat on the motor shaft, measured from the flat to the far side (0 = round)
motor_shaft_flat = 4.5; // [0:0.1:8]

/* [Housing] */
// Side plate thickness (must exceed pin_stick + 1.5)
plate_t = 6; // [4:0.5:12]
// How many pitches of zipped column the housing grips above the sprockets
guide_pitches = 2.5; // [1.5:0.25:5]
// Length of chain track on each side inside the housing
tail_len = 30; // [10:5:120]
// Length of one printable tail rail section (straight storage only)
rail_len = 180; // [60:10:300]
// Screw size that holds the plates together
bolt_d = 4; // [3:0.5:6]

/* [Column guide] */
// Add a guide that rests on top of the housing, held by sprung tongues between the side plates, with a spring loaded rub pad on the back of each chain
column_guide = true;
// Height of the guide above the housing, which is also the length of its rub pads. A taller guide holds the column straighter and presses harder.
guide_height = 32; // [12:1:60]
// How far each rub pad is pushed back by the chain. More presses harder.
guide_preload = 0.5; // [0:0.1:1.5]
// Thickness of the leaf spring behind each rub pad. Thicker presses much harder.
guide_spring_t = 0.8; // [0.6:0.1:2]
// How much wider the guide's tongues are than the gap between the side plates, each side. More grips the housing harder.
guide_grip = 0.4; // [0:0.05:1]

/* [Scissor stabiliser] */
// Add four stacks of scissor links round the column, between a frame that stands over the machine and a frame on the top plate. They hold a platform level; the column still does the lifting.
scissors = true;
// Shorter side of the bed the frame is printed on. The frame and the arms are made as long as it allows: longer arms mean fewer stages and less play.
scissor_bed = 256; // [180:1:400]
// Arm length between its end pins. 0 makes it as long as the frame allows.
scissor_arm = 0; // [0:1:350]
// Steepest the arms may stand with the column fully up. Steeper needs fewer stages.
scissor_max_angle = 52; // [35:1:65]

/* [Printer] */
// Usable bed width for the multi-link plates
bed_x = 200; // [100:10:400]
// Usable bed depth for the multi-link plates
bed_y = 200; // [100:10:400]

/* [Fits - tune to your printer] */
// Sliding clearance between moving printed faces
fit = 0.2; // [0.05:0.01:0.5]
// Extra on the holes that the pin turns in (the two cheeks)
pin_free = 0.35; // [0.1:0.01:0.8]
// Extra on the hole that grips the pin (the knuckle; make negative for a tighter press)
pin_grip = 0.05; // [-0.2:0.01:0.3]
// Diameter of printed pins (plate_pins) as a percentage of pin_d. Small holes print undersize, so a printed pin has to be thinner than the hole it is drawn for.
printed_pin_percent = 90; // [75:1:105]
// Height of the snap ridge on each side of a printed pin at mid length. It clicks into a groove of matching depth inside the knuckle, which holds the pin centred. 0 for a plain pin and no groove.
pin_ridge = 0.25; // [0:0.05:0.5]
// Clearance along the pin between one link's knuckle and the next link's cheeks, above and below it
layer_gap = 0.25; // [0.1:0.01:0.6]
// Clearance of the sprocket seat around the knuckle (absorbs the polygon effect)
seat_clear = 0.4; // [0.2:0.05:1]

/* [Hidden] */
$fa = 4;
$fs = 0.4;
eps = 0.01;

include <lib/zc_derived.scad>
include <lib/zc_link.scad>
include <lib/zc_drive.scad>
include <lib/zc_path.scad>
include <lib/zc_housing.scad>
include <lib/zc_gearbox.scad>
include <lib/zc_magazine.scad>
include <lib/zc_cap.scad>
include <lib/zc_guide.scad>
include <lib/zc_enclosure.scad>
include <lib/zc_scissor.scad>
include <lib/zc_parts.scad>

zc_main();
