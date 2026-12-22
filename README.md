# Zip chain actuator

A parametric, 3D printable zip chain (rigid chain) actuator in OpenSCAD. Two
chains that each bend only one way are driven up through a housing by a pair
of geared sprockets. As the links straighten they hook into the opposite
chain, half a pitch out of step, and leave the housing as one rigid column.
Run the motor backwards and the column unzips into two flexible chains, which
wind into a flat coil on each side.

Built for a globe drop: the column carries a round plate with four mounting
holes, a worm gearbox holds it wherever the motor stops, an overspeed catch
locks the shafts if the column ever starts to fall, and a box hides
everything that moves. Every shaft turns on standard 608 skateboard bearings,
the chain can roll on bearings too, and one `size` setting scales the whole
machine up, cutting the parts that outgrow the print bed into tiles.

**[Open the designer in your browser](https://davidwnek.github.io/rigid-chain-actuator/)**
to set the sizes, watch it zip and spool, and download the STL files. Nothing
to install.

![links zipping together while the stored chain spools into its coil](preview/zip_and_spool.gif)

![globe drop](preview/globe_drop.gif) ![zip close-up](preview/zip_closeup.gif)

This has been checked in software only. Nothing has been printed or load
tested yet, so treat the fits as starting points.

## Use it in the browser

The [designer](https://davidwnek.github.io/rigid-chain-actuator/) runs OpenSCAD
in the page. Change a setting and the model re-renders in a second or two. It
opens with the column running up and down. **Zip point** and **Coil** move in
close and slow it down so you can watch the links lock and the chain wind on,
and the slider sets the height by hand. Cutaway takes off the near side plate
and the near panel of the enclosure. The right-hand panel shows travel, the
bill of materials and any warnings, and makes each STL (or all of them as one
zip) from the current settings. The address bar holds the settings, so a link
to the page is a link to your design.

## Use it in OpenSCAD

1. Open `zipchain.scad` in a recent OpenSCAD (2025 or later) and show the Customizer.
2. With `part` on `assembly`, drag `extend` to watch it zip. Tick `animate`
   and use View > Animate (FPS 20, Steps 100) to run it.
3. Change sizes. The console prints travel, the bill of materials and any
   warnings. Presets are in the Customizer's drop-down.
4. Check that nothing collides and that every plate prints without support,
   then export:

```bash
python3 tools/check_fit.py
```

```bash
python3 tools/check_print.py
```

```bash
tools/export_stl.sh
```

All three take the same `-D name=value` overrides, or `-p zipchain.json -P "Tall 1 m"`.
The fit check sweeps the column through one pitch of travel and takes several
minutes; `--jobs 4` runs four positions at a time. The print check slices each
plate (tile by tile, if it has been cut up) into layers and looks for plastic
with nothing under it; it needs `numpy`.

## Size, and printing it big

`size` scales the machine: every printed shape grows by that factor, and the
travel with it. The things you buy do not scale. Pins, bearings, axles, bolts
and the motor stay the sizes you set, and the printing clearances (`fit`,
`pin_free` and the rest) stay what your printer needs.

| `size` | Pitch | Column | One link on the bed | Good for |
|---|---|---|---|---|
| 1 | 25 mm | 35 x 22 mm | 32 x 37 mm | a foam or paper globe |
| 2 | 50 mm | 70 x 43 mm | 60 x 71 mm | a couple of kilograms |
| 3 | 75 mm | 105 x 65 mm | 88 x 105 mm | heavier loads, with a NEMA 23 |

At `size` 3 a link plate (`plate_links_A`) holds exactly four links on a
256 x 256 mm bed, which is the "A1 bed, four links a plate (3x)" preset. The
sync gears are then 237 mm across and still print in one piece. Go much past
3.2 on that bed and they no longer fit, and neither gears, sprockets, the worm
wheel, the gearbox case nor the top plate can be cut up. The report warns when
one of them is too big.

**Tiles.** The side plates, the cover and the magazine plates are flat, so
when one is larger than `bed_x` x `bed_y` the model cuts it into a grid of
tiles. Dovetail keys along each seam lock the tiles together in the plane of
the plate, and the bolts and axles that hold the stack together hold them
flat. Seams are moved off the shafts and every bolt hole, and the report
checks that each tile has a bolt of its own. `tile` picks the piece that a
`plate_...` part shows; the report says how many each plate has, and the
export script and the browser designer write one file per tile. At the A1
preset that is 8 tiles for each side plate and the cover, and 4 for each
magazine plate.

A dovetail stops the tiles pulling apart or sliding along the seam, but not
one tile lifting out past the next. Glue the seams, and bolt the finished
housing down to a flat board.

## The top plate

The column ends in a round plate with four mounting holes, on a boss that
sockets over the cap and is held by one cross pin. It is sized from the column
(80 mm across at the default sizes). Set `top_plate_d` for a different
diameter and `top_hole_d` for the holes.

## The drive

`drive` picks how the motor turns the two sprocket shafts.

| | `worm` (default) | `pinion` |
|---|---|---|
| Reduction at the default sizes | 30:1 (`worm_teeth`) | 4.25:1 |
| One motor turn lifts | 5 mm | 35 mm |
| Motor off | the column should stay where it is | the load can run it back down |
| Motor | lies flat along the housing | stands out from the cover |
| Extra parts | worm, worm wheel, gearbox case | pinion |

The worm gearbox is sized from the rest of the design: it uses the same tooth
size as the two gears that keep the sprockets in step, and the worm is as
thick as the motor shaft and its own bearing need. The worm pushes onto the
motor's D shaft and runs under a helical wheel. Three dogs on the wheel reach
through the cover into sockets in one of the gears, so the torque goes from
wheel to gear through a ring of plastic 30 mm across, and nothing printed has
to carry it through a thin shaft. The load pushes the worm away from the
motor. An 8 mm pin in its far end turns in a 608 bearing in the end of the
case, and the worm's end bears on a printed washer against that bearing, so
the motor's bearings carry no thrust.

`motor` sets the frame. A NEMA 17 is fixed with four M3 screws from inside the
case. A NEMA 23 is fixed with four M5 bolts and nuts, and is the one to use
from about `size` 2 up. As a rough estimate that allows for the large losses
in a printed worm, a typical NEMA 17 lifts about 4 kg through the 30:1 worm at
`size` 3 and a NEMA 23 about 20 kg. Set `motor_shaft_d` and `motor_shaft_flat`
to suit (6.35 mm and about 5.85 mm for most NEMA 23 motors).

## Bearings

**Axles.** Each sprocket shaft is a length of M8 threaded rod that does not
turn. It is clamped between the plain side plate and the cover (or, on the
driven side, the gearbox case) with a nut and washer at each end. The printed
gear, sprocket and worm wheel turn round it on 608 bearings (8 x 22 x 7 mm)
pressed into pockets in their ends. Printed tubes on the axle sit between the
bearings' inner rings, and raised rings on the plates touch only the inner
rings, so the nuts can be done up tight without pinching anything that turns.
The worm drive takes six 608 bearings and the pinion drive four, and the
overspeed catch two more. `bearing_fit` sets how tight the pockets are.

The key that joins a gear to its sprocket is hollow, to let the axle through,
so it is thicker than a solid one would need to be.

**Chain.** `pin_bearing` puts a bearing on each end of every chain pin, where
it rolls in the tracks in the side plates and round the coil instead of
sliding. The bearing's bore becomes the pin's diameter.

| `pin_bearing` | Bore x outside x width | Fits from about |
|---|---|---|
| `MR63` | 3 x 6 x 2.5 mm | `size` 1, with `plate_t` raised to 7 |
| `623` | 3 x 10 x 4 mm | `size` 1.5 |
| `625` | 5 x 16 x 5 mm | `size` 1.75 |
| `688` | 8 x 16 x 5 mm | `size` 1.75 |
| `608` | 8 x 22 x 7 mm | `size` 2.4 |

A bearing has to be no wider across than the link's knuckle, or its track cuts
into the guide blocks; the report says when it is, and when the side plates
are too thin for the deeper tracks. The chain takes two bearings a pin, which
is 84 for the 20 + 20 links of the A1 preset. Each one is kept on its pin by
the 2 mm of pin beyond it: a push-on retaining washer, or a drop of
threadlocker in the bore.

The worm prints standing on that far end, so one side of its thread always
faces the bed. The thread is a buttress: the side that faces the bed leans at
45 degrees, which prints without support, and the side that faces up is steep.
The steep side is the one the load bears on, and it is the cleanly printed one.

## If something fails

Three things stand between a failure and the column coming down. None of them
makes it safe to stand under.

**The worm.** With the motor off, unplugged or burnt out, the worm's shallow
lead angle holds the column where it is. Nothing has to act. This covers a
power cut and a dead motor or driver, and it is why `worm` is the default
drive.

**The overspeed catch** (`overspeed_catch`, on by default) covers what the
worm cannot: something breaking between the motor and the sprockets, such as
a stripped worm wheel, sheared dogs or a loose motor coupling. A small pinion
on a third axle meshes with one of the sync gears and spins a rotor inside a
toothed cup on the outside of the cover. The rotor carries two pawls on steel
pins, each held in against the hub by a leaf spring printed in one piece with
it. At working speed they stay in. If the column starts to drop, the rotor
spins up, the pawls swing out, and the first one to meet a tooth jams between
rotor and cup and stops both shafts. There is no wiring and nothing to
switch on. To release it, drive the column up a little: the teeth push the
pawls back in.

- The report gives the speed it should trip at: about 0.4 m/s of fall at the
  default sizes, several times faster than a stepper drives the column through
  the worm, and reached after the column has dropped a centimetre or two. That figure is calculated
  from the stiffness of printed plastic, so expect it to be out by a wide
  margin. `catch_hold` moves it: lower trips sooner.
- **Test it before relying on it.** Before it goes on the machine, sit the
  rotor in the cup on its axle and hold the cup. Turn the pinion slowly both
  ways: it must turn freely. Then flick it
  sharply clockwise, seen from the pinion end: it must lock, and free itself
  when turned back. If it will not lock, lower `catch_hold` and print the
  pawls again. With the pinion drive, which the load can run backwards, also
  try it in place: lift a light load a little, cut the motor's power, and it
  should stop within a few centimetres.
- The pawls only work one way up. Lumps on the rotor's hub stop one going on
  upside down; if a pawl will not drop flat onto the disc, turn it over.
- A printed spring slowly relaxes. That makes the catch trip sooner, not
  later, so the sign of an old one is that it locks when the column is driven
  down fast. Print new pawls.
- It stops the shafts, so it does nothing for a snapped link or pin, a column
  that buckles, or sync gears that strip between the catch and the sprockets.
  The stop is abrupt and goes through the teeth of one sync gear, which is
  fine for a globe of a few kilograms and not for much more.
- With the pinion drive one motor turn moves the column 35 mm, so a fast
  descent is not far below the trip speed. The report warns when driving the
  column down fast could set the catch off.

**A brake on the motor.** If you want the motor's own shaft held as well, buy
a stepper with a power-off brake on its back (they are sold as "brake
motors"); it clamps the shaft whenever its coil is not powered. Nothing is
printed for it. Set `motor_brake` to the brake's length and the picture, the
enclosure and the checks make room for it. It adds little to a worm drive,
which already holds, and it is the thing to add to a pinion drive, which does
not: there the brake holds the load with the power off and the catch covers
the gears.

## The enclosure

With `enclosure` ticked the model adds a plain box over the housing, the
gearbox and both coils. The column comes up through a slot in the roof, and
the cap plugs that slot when the column is down. At the default sizes the box
is about 549 x 130 x 208 mm.

Every panel is a flat rectangle. The model splits each one into tiles that fit
`bed_x` x `bed_y`, or you can cut the panels from sheet: set `enc_wall` to the
sheet's thickness and take the sizes from the report. Slotted strips hold the
box together and close the seams: joining strips between tiles and corner
strips between panels. Foot clips screw to the board and hold the panels 3 mm
clear of it, which leaves a gap for the motor cable and for air.

The box has to clear the coils, so the column's lowest position is higher and
you lose about two links of travel. It is also the largest print in the
project (about 960 g at the default sizes). The report gives the figures for
your design. The enclosure needs coiled storage.

## Where the stored chain goes

`storage` picks one of two layouts.

| | `coil` (default) | `straight` |
|---|---|---|
| Stored chain | winds into a flat spiral beside the column | runs straight out along rails |
| Width at the default sizes | about 0.55 m | about 1.6 m |
| Extra parts | 4 magazine plates (2 + 2 mirrored) | 8 rail sections |
| Friction | higher: the chain is pushed round a curve | lowest |

A chain bends only the way it wraps its sprocket, so the coil turns the same
way and the chain is fed in from the outside. Each magazine is two open-frame
plates with a spiral groove for the pin ends. They key into the ends of the
side plates with dovetails and bolt together through half-height spacers.

## What to print (default sizes)

| Part | Qty | How it sits on the bed |
|---|---|---|
| `plate_links_A` / `plate_links_B` | 30 links each | as exported, hook layer down |
| `plate_cap` | 1 | as exported |
| `plate_top` | 1 | as exported: top face down, boss up |
| `plate_sprocket` | 2 | as exported: toothed disc down, hub up |
| `plate_gear` | 2 | gear down, shaft up |
| `plate_worm` | 1 | as exported: standing on its plain end, bore up, with a brim |
| `plate_worm_wheel` | 1 | wheel down, dogs up |
| `plate_gearbox` | 1 | as exported, open side up |
| `plate_spacers` | 1 | the tubes that go on the axles, and the worm's thrust washer |
| `plate_catch` | 1 | as exported: the catch's rotor, pinion down, and its two pawls, springs down |
| `plate_catch_case` | 1 | as exported: the catch's cup, open side up |
| `plate_side_drive`, `plate_side_plain`, `plate_cover` | 1 each | outer face down; every `tile` of each, if they are cut up |
| `plate_magazine`, `plate_magazine_mirror` | 2 each | outer face down, groove up (163 x 190 mm) |
| `plate_enc_side` | 6 | flat |
| `plate_enc_end` | 2 | flat |
| `plate_enc_roof` | 3 | flat; `enc_tile` picks the tile, and the report says which one has the slot |
| `plate_enc_corners`, `plate_enc_joins` | 1 plate each | the full set of strips, standing up, with a brim |
| `plate_enc_feet` | 1 plate | the full set of foot clips |
| `plate_pinion` (pinion drive only) | 1 | flat |
| `plate_rail` (straight storage only) | 4 per side | as exported, a U channel |

Link B is the mirror image of link A. One dimple on the face marks an A link,
two mark a B link.

Nothing needs supports, so turn them off in the slicer. Every STL is already
the right way up. `tools/check_print.py` slices each plate and confirms it:
no overhang steeper than 45 degrees, and no bridge longer than 12 mm (the
longest are the sockets for the worm wheel's dogs, under the gears). A few
things in the shapes are there only for that:

- **Links.** The knuckle at a link's upper pin stands on the bed, as tall as
  the two lower layers together. The lower pin has one cheek, in the top
  layer, and its underside slopes at 45 degrees so that it can reach out over
  the next link's knuckle. That is why the top layer is thick (`t_roof`). The
  ceilings of the sockets slope the same way.
- **Sprockets.** The toothed disc lies on the bed. The spacer that would have
  been under it is a boss on the drive side plate instead.
- **Holes that lie on their sides** (the screw holes in the feet, the holes in
  the ends of the gearbox, the cross pin in the top plate) are teardrops.
- **Bearing pockets that open on the bed** have a ceiling that rises at 45
  degrees to the axle's hole.

Hardware, at the default sizes (the report lists it for your design): 3 mm
pins (dowel pins or cut rod) at the length the report gives, eight 608
bearings, M8 threaded rod for the three axles (115 mm, 70 mm and 100 mm for
the catch) with six nuts and washers, an 8 mm pin 20 mm long for the worm, two
more 3 mm pins 13 mm long and two M3 x 8 countersunk screws for the catch, M4
bolts and nuts, a NEMA 17 stepper with a 5 mm D shaft, four M3 x 8 screws for
the motor and four M3 x 12 for the gearbox, and wood screws to fix the unit and the enclosure's
feet to a board.

## Putting it together

0. If the big plates came as tiles, join them first: press each tile's keys
   into its neighbour's sockets on a flat surface, with glue in the seams.
1. Pin each chain. Lay a link's cheek over the knuckle of the link below it
   and press a pin through: it turns in the cheek and grips in the knuckle.
   Pin the top link of each chain into the cap. With `pin_bearing`, slide a
   bearing onto each end of every chain pin and fix it there (the cap's cross
   pin takes none).
2. Press the bearings in: one into the hub of each sprocket, one into the flat
   face of each gear, one into the outer face of the worm wheel and one into
   the pocket in the far wall of the gearbox case. Press the 8 mm pin into the
   end of the worm.
3. Build the gearbox. Lay the case open side up, drop the thrust washer over
   the worm's pin and lower the worm in with the pin in its bearing. Push the
   motor's shaft through the other end wall into the worm and fix the motor:
   four M3 x 8 screws from inside the case for a NEMA 17 (the holes in the far
   wall let a hex key reach them), or four M5 bolts with nuts for a NEMA 23.
   Push the long axle up through the hole in the case's floor, with a nut and
   washer under it, and lower the worm wheel onto it, bearing first, turning
   the worm to let the teeth in. Then the shorter printed tube.
4. Lower the cover over the wheel's dogs, outer face down, and drive the four
   screws through it into the case. Push the short axle up through the cover's
   other hole, with a nut and washer under it. Drop a gear over each axle,
   bearing first, **with the two small timing holes pointing at each other**.
   The gear on the long axle takes the wheel's three dogs in its sockets; the
   worm locks the wheel, so that gear only goes on three ways. If its timing
   hole cannot point straight at the other gear, set the second gear so that
   its hole is the mirror image of the first. Slide a long printed tube down
   each axle, inside the gear's hollow shaft.
5. Lower the drive side plate over the gear shafts. Slide a sprocket onto each
   D key, toothed disc first so that it rests on the plate's boss, hub and
   bearing uppermost. (It only goes onto the key one way round.)
6. Press a magazine plate into the dovetails at each end of the drive side
   plate, groove up. On the left end (chain A, seen from the plain side) that
   is a `plate_magazine`; on the other end a `plate_magazine_mirror`.
7. Lay the chains in: pin ends in the grooves, knuckles in the sprocket seats,
   tails wound into the spirals.
8. Close with the plain side plate and the other two magazine plates (each
   end takes one plate of each kind, so the pair mirror each other), and bolt
   through: the hub, the two posts and the foot of each magazine. Put a washer
   and nut on each axle and tighten them: they clamp the bearings' inner rings
   and the tubes, and everything printed should still turn freely.
9. Screw the housing and the magazines to a board through their feet. The unit
   is narrow front to back and will tip over if it is not fixed down.
10. Fit the overspeed catch, from outside the cover. Press its two bearings
    into the rotor's hub, one on top of the other, and its two short pins into
    the holes in the rotor's disc. Drop a pawl over each pin, spring side down,
    easing the end of the spring out onto the hub. Do the flick test described
    under "If something fails". Then push the catch's axle through from the
    plain side plate, with a washer and nut behind it. From the cover side
    slide the last printed tube down the axle, then the rotor, pinion first
    through the hole in the cover, turning it until its teeth find the gear.
    Put the cup over the rotor, drive the two countersunk screws down the
    wells in its ears into the cover, and finish with a washer and nut.
11. Build the enclosure round it. Screw the foot clips to the board and stand
   the wall panels in them, with a joining strip between tiles. Slide corner
   strips down the four upright corners. Push corner strips onto the edges of
   the roof and lower it onto the walls, slot over the cap. A drop of glue in
   the strips makes it permanent; leave one long wall dry so you can get back
   in.
12. Sit the top plate on the cap's tenon, above the roof, and push its pin
    through the boss.

With the pinion drive there is no gearbox: both axles start at the cover, and
the motor screws to the outside of the cover with the pinion on its shaft.

## Things to know

- Travel is roughly `(links_per_chain - 6) x pitch`, and about two links less
  with the enclosure.
- A magazine plate grows with the travel. When it is bigger than
  `bed_x` x `bed_y` it is cut into tiles; the "Tall 1 m" preset sets a
  256 mm bed, where its 222 x 244 mm plates print whole.
- The worm's shallow lead angle (about 6 degrees) should hold the column with
  the motor off. The pinion drive will not, unless its motor has a brake.
  Neither has end stops, so set travel limits in whatever drives the stepper.
  See "If something fails" for what the overspeed catch does and does not
  cover.
- A printed worm wears. Grease it. Bearings take the friction out of the
  shafts and the chain, but the worm's thread still slides on the wheel, and
  that is where a heavy load will show first.
- Each link hangs on the next by one cheek and one pin, held on by the pin's
  press fit in the knuckle. If a pin pushes in too easily, lower `pin_grip`
  or add a drop of glue in the knuckle. The console warns if `t_roof` leaves
  the cheek too thin.
- `fit`, `pin_free` and `pin_grip` depend on your printer. Print two A links
  and two B links first, pin them, and check they zip and bend freely before
  printing the rest. Every bit of play in the joints shows up as lean at the
  top of a tall column, so use the tightest fits that still move.
- Keep the load centred. At `size` 1 this is for a foam or paper globe. A
  larger `size` with a NEMA 23 carries more, but the column, the worm and the
  tiled plates are printed plastic and none of it has been load tested: work
  up to your load in steps, and never use it for anything a person could be
  under.

## What is in here

| Path | What |
|---|---|
| `zipchain.scad` | the model: parameters at the top, then the includes |
| `lib/` | links, sprockets and gears, chain path, housing, worm gearbox, overspeed catch, tile cutting, magazine, cap and top plate, enclosure, assembly |
| `zipchain.json` | Customizer presets |
| `tools/check_fit.py` | collision sweep (Python standard library + `openscad`) |
| `tools/check_print.py` | slices each plate and reports anything that would need support (Python with `numpy` + `openscad`) |
| `tools/test_check_print.py` | tests for the print check, on shapes with known answers |
| `tools/export_stl.sh` | exports every printable part to `stl/` |
| `index.html`, `web/` | the browser designer served by GitHub Pages |
| `web/vendor/openscad/` | the official OpenSCAD WebAssembly build (GPL, see its README) |

The browser designer has no build step. To run it locally, serve this folder
with any static web server, for example:

```bash
python3 -m http.server 8000
```
