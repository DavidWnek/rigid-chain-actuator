# Zip chain actuator

A parametric, 3D printable zip chain (rigid chain) actuator in OpenSCAD. Two
chains that each bend only one way are driven up through a housing by a pair
of geared sprockets. As the links straighten they hook into the opposite
chain, half a pitch out of step, and leave the housing as one rigid column.
Run the motor backwards and the column unzips into two flexible chains, which
wind into a flat coil on each side.

Built for a light globe drop: the column carries a round plate with four
mounting holes, a worm gearbox holds it wherever the motor stops, and a box
hides everything that moves.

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
minutes. The print check slices each plate into layers and looks for plastic
with nothing under it; it needs `numpy`.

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
| Extra parts | worm, worm wheel, gearbox case, thumb knob | pinion |

The worm gearbox is sized from the rest of the design: it uses the same tooth
size as the two gears that keep the sprockets in step, and the worm is as
thick as the motor shaft needs. The worm pushes onto the motor's D shaft and
runs under a helical wheel, whose shaft passes through the cover and plugs
into one of the gears with a six tooth spline as wide as the shaft. The load pushes the worm away
from the motor. Its far end stands in a pocket in the end of the case and
pushes on the bottom of it, so the motor's bearings carry no thrust.

The worm prints standing on that far end, so one side of its thread always
faces the bed. The thread is a buttress: the side that faces the bed leans at
45 degrees, which prints without support, and the side that faces up is steep.
The steep side is the one the load bears on, and it is the cleanly printed one.

## The column guide

`column_guide` adds a block that rests on top of the housing and steadies the
column where it leaves it. It needs no screws: two tongues hang down into the
open pockets between the side plates, one each side of the column, and each
tongue is a pair of leaves with a raised land that is `guide_grip` wider than
the gap, so the leaves spring in and hold. Push it down by hand until it sits
on the plates.

Above the housing a rub pad bears on the back of each chain. Each pad stands
on the middle of a thin leaf spring and is drawn `guide_preload` nearer the
column than the chain's back, so the two pads always squeeze the column
between them and take up the play the housing leaves it. The pads are long
enough to bridge the notch at every joint.

It fits the housing as it is: no other part changes. With the defaults each
pad should press with something like 5 N, by calculation only. `guide_height`
sets how tall the guide and its pads are; the press goes up with it. If the
column drags, lower `guide_preload`; if it still rattles, raise it, or raise
`guide_spring_t`, which stiffens the spring much faster. A smear of grease on
the pads helps. The guide sits inside the enclosure.

## The scissor stabiliser

The column lifts well but leans: every joint in it has a little play. The
scissor stabiliser (`scissors`, on by default) keeps a platform level without
changing anything in the machine.

A square frame stands over the machine on four legs, screwed to the same
board, clear of the enclosure. A second frame rides above the column's top
plate on two bridges, bolted through the top plate's four holes. On each of
the four sides a stack of scissor links joins the two frames. One end of each
stack is pinned to its rail and the other slides in a slot, top and bottom, so
a stack holds its top rail parallel to its bottom rail in its own plane. Two
sides hold the platform one way and the other two the other way. The column
still does all the lifting.

- `scissor_bed` is the shorter side of the bed the frame is printed on. The
  frame and arms are made as long as it allows, because longer arms need
  fewer stages and every stage adds play. At 256 mm the default machine needs
  four stages of 197 mm arms. The rails, bridges, legs and arms need that
  bed; the corner blocks, feet and spacers fit any printer.
- The platform goes on the top frame, which has a thread in the top of each
  corner. It is higher than the top plate was: a folded stack is taller than
  the gap above the machine, so the bridges lift the top frame instead of
  giving up travel. The report gives its height.
- Every pivot is an M3 screw with a lock nut, done up until the play is gone
  and backed off until the arm just turns. The report lists the screws.
- How level it holds depends on how well those holes print. Nothing here has
  been load tested.

## The enclosure

With `enclosure` ticked the model adds a plain box over the housing, the
gearbox and both coils. The column comes up through a slot in the roof, and
the cap plugs that slot when the column is down. At the default sizes the box
is about 549 x 118 x 208 mm.

Every panel is a flat rectangle. The model splits each one into tiles that fit
`bed_x` x `bed_y`, or you can cut the panels from sheet: set `enc_wall` to the
sheet's thickness and take the sizes from the report. Slotted strips hold the
box together and close the seams: joining strips between tiles and corner
strips between panels. Foot clips screw to the board and hold the panels 3 mm
clear of it, which leaves a gap for the motor cable and for air.

The box has to clear the coils, so the column's lowest position is higher and
you lose about two links of travel. It is also the largest print in the
project (about 930 g at the default sizes). The report gives the figures for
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
| `plate_pins` (instead of steel pins) | 1 plate | the 63 pins and 4 spare, lying down on their flats |
| `plate_cap` | 1 | as exported |
| `plate_top` | 1 | as exported: top face down, boss up |
| `plate_guide` | 1 | as exported: top face down, tongues up (optional) |
| `plate_sc_arms` | 32 arms | scissor arms, a bed full at a time (optional, as are the next six) |
| `plate_sc_rail` | 8 | as exported: lands up |
| `plate_sc_leg` | 4 | as exported, lying down |
| `plate_sc_block` | 4 | as exported |
| `plate_sc_foot` | 4 | as exported, on its side |
| `plate_sc_bridge` | 2 | flat |
| `plate_sc_spacers` | 8 on one plate | as exported |
| `plate_sprocket` | 2 | as exported: toothed disc down, hub up |
| `plate_gear` | 2 | gear down, shaft up |
| `plate_worm` | 1 | as exported: standing on its plain end, bore up, with a brim |
| `plate_worm_wheel` | 1 | wheel down, shaft up |
| `plate_knob` | 1 | knob down, shaft up |
| `plate_gearbox` | 1 | as exported, open side up |
| `plate_side_drive`, `plate_side_plain`, `plate_cover` | 1 each | outer face down |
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
no overhang steeper than 45 degrees, and no bridge longer than 8 mm (the
longest are the blind sockets under the gears). Three things in the shapes
are there only for that:

- **Links.** Each joint is a fork and a tongue. The tongue is the knuckle at
  a link's upper pin; the fork is a cheek below it and a cheek above it at the
  next link's lower pin, so the pin passes through three eyes and the knuckle
  is shut in between the cheeks. A knuckle hanging at mid height would need
  support, so it grows up and out at 45 degrees from the wall beside it, and
  the bottom cheek is a low cone that fits underneath. The top cheek's
  underside slopes at 45 degrees too, so that it can reach out over the
  knuckle. That is why the top layer is thick (`t_roof`). The ceilings of the
  sockets slope the same way.
- **Sprockets.** The toothed disc lies on the bed. The spacer that would have
  been under it is a boss on the drive side plate instead.
- **Holes that lie on their sides** (the screw holes in the feet, the holes in
  the ends of the gearbox, the cross pin in the top plate) are teardrops.

Hardware: 3 mm pins (dowel pins or cut rod) at the length the console prints,
M4 bolts and nuts, a NEMA 17 stepper with a 5 mm D shaft, four M3 x 8 screws
for the motor and four M3 x 12 for the gearbox, and wood screws to fix the
unit and the enclosure's feet to a board.

The pins can be printed instead of bought. `plate_pins` is the full set with
four spare. Each pin lies on the bed, so the layers run along it, on a small
flat that lets it print without support. Printed pins are far weaker than
steel, so use them only for a light load.

A printed pin is drawn thinner than its hole, because small holes print
undersize and a pin prints a little fat: `printed_pin_percent` sets its
diameter as a share of `pin_d`, 90 to start with. It is held by a snap, not
by a press fit. A low ridge on each side of the pin at mid length clicks into
a groove inside the knuckle, which leaves the same length showing at both
ends. A slot through the middle of the pin lets its two sides spring together
so that the ridge can pass through the holes on the way in.

Print one pin (`plate_pin`) and try it in a link before printing the set. If
the body of the pin will not slide in, lower `printed_pin_percent`; if it
rattles, raise it. If the ridge is too hard to push through, or does not
hold, change `pin_ridge`. Only the pins have to be printed again to try
either: the groove is 0.15 mm deeper than the ridge, so links already printed
take a slightly taller one. Setting `pin_ridge` to 0 gives a plain pin and no
groove. The groove does no harm with steel pins.

## Putting it together

1. Pin each chain. Slide a link's forked end straight down over the knuckle
   of the link below it, bottom cheek under the knuckle and top cheek over
   it, and press a pin through all three: it turns in the cheeks and grips in
   the knuckle. A printed pin goes in until its ridge clicks into the
   knuckle, with the same length showing on both sides. Pin the top link of
   each chain into the cap the same way.
2. Build the gearbox on the cover. Push the worm onto the motor shaft and feed
   it through the large hole in the end of the case until its tip sits in the
   far wall. Fix the motor with four M3 x 8 screws from inside the case; the
   holes in the far wall let a driver reach them (11 mm, for a bit driver
   with a 9 mm shaft; `motor_key_hole` changes it). Push the thumb knob's
   hexagonal shaft through the small hole in the far wall into the end of the
   worm; a drop of glue in the socket keeps it there. Push the worm wheel's shaft
   through the cover from its outer face, lower the case over the wheel (the
   worm turns to let the teeth in), and drive four M3 x 12 screws through the
   cover into the case.
3. Rest the cover on the gearbox, inside face up, and prop its ends level.
   Drop one gear onto the wheel's splined end and the other onto the round
   stub, **with the two small timing holes pointing at each other**. The worm
   locks the wheel, so the first gear only goes on six ways. If its timing
   hole cannot point straight at the other gear, set the second gear so that
   its hole is the mirror image of the first.
4. Lower the drive side plate over the gear shafts. Slide a sprocket onto each
   D key, toothed disc first so that it rests on the plate's boss, hub
   uppermost. (It only goes onto the key one way round.)
5. Press a magazine plate into the dovetails at each end of the drive side
   plate, groove up. On the left end (chain A, seen from the plain side) that
   is a `plate_magazine`; on the other end a `plate_magazine_mirror`.
6. Lay the chains in: pin ends in the grooves, knuckles in the sprocket seats,
   tails wound into the spirals.
7. Close with the plain side plate and the other two magazine plates (each
   end takes one plate of each kind, so the pair mirror each other), and bolt
   through: the hub, the two posts and the foot of each magazine.
8. Screw the housing and the magazines to a board through their feet. The unit
   is narrow front to back and will tip over if it is not fixed down.
9. If you printed the column guide, lower it over the column and push its
   tongues down between the side plates until it sits on top of the housing.
10. Build the enclosure round it. Screw the foot clips to the board and stand
   the wall panels in them, with a joining strip between tiles. Slide corner
   strips down the four upright corners. Push corner strips onto the edges of
   the roof and lower it onto the walls, slot over the cap. A drop of glue in
   the strips makes it permanent; leave one long wall dry so you can get back
   in.
11. Sit the top plate on the cap's tenon, above the roof, and push its pin
    through the boss.

12. For the scissor stabiliser, build the two frames first. Screw two rails to
    each leg from the inside of the corner, with the lands facing out and the
    slots all at the same end: the rails along the machine go in the upper
    holes and the rails across it in the lower ones. Do the same with the
    four corner blocks for the top frame. Stand the leg frame over the
    machine and screw its feet to the board. Bolt the two bridges to the top
    plate, lugs up, set the top frame on them with the lugs inside the rails
    that cross the machine, and screw through the lugs.
13. Build each side's stack on the bench: pairs of arms crossed on a screw
    through their middle holes, pairs joined end to end. On every side the
    arms that slope up from the pinned end are the inner layer. Screw the
    inner arm's bottom end into the leg through the round hole in the bottom
    rail, and bolt the outer arm's bottom end through the slot with a spacer
    under it. At the top the outer arm takes the pinned end, with a spacer,
    and the inner arm the slot.

With the pinion drive, step 2 is: screw the motor to the outside of the cover
and push the pinion onto its shaft. Both gears then sit on round stubs.

## Things to know

- Travel is roughly `(links_per_chain - 6) x pitch`, and about two links less
  with the enclosure.
- A magazine plate grows with the travel. The console warns when it is bigger
  than `bed_x` x `bed_y`; the "Tall 1 m" preset needs about 222 x 244 mm.
- The worm's shallow lead angle (about 6 degrees) should hold the column with
  the motor off. The pinion drive will not. Neither has end stops, so set
  travel limits in whatever drives the stepper.
- A printed worm wears. Grease it, and keep the load light.
- The thumb knob on the far end of the worm winds the column by hand: one
  turn moves it as far as one motor turn (5 mm with the defaults), so full
  travel is a lot of turns. Turn it only with the motor's driver switched
  off, or the motor will fight you. It turns with the worm when the motor
  runs, so keep fingers and cables clear. It sits inside the enclosure;
  `worm_knob` leaves it out.
- Each joint is closed: the knuckle sits between the next link's two cheeks
  and the pin passes through all three, so a link cannot slide off its pin,
  and the pin is loaded on both sides of the knuckle. A steel pin is held by
  its press fit in the knuckle (`pin_grip`), a printed pin by its snap ridge
  (`pin_ridge`), and both by the housing's grooves while they are inside
  them. If a steel pin pushes in too easily, lower `pin_grip` or add a drop
  of glue in the knuckle. The console warns if `t_roof` leaves the top cheek
  too thin, if the knuckle is too small for the bottom one, or if the middle
  of the pin does not fall inside the knuckle.
- `fit`, `pin_free` and `pin_grip` depend on your printer. Print two A links
  and two B links first, pin them, and check they zip and bend freely before
  printing the rest. Every bit of play in the joints shows up as lean at the
  top of a tall column, so use the tightest fits that still move.
- Keep the load light and centred. This is sized for a foam or paper globe,
  not for anything heavy, and not for anything a person could be under.

## What is in here

| Path | What |
|---|---|
| `zipchain.scad` | the model: parameters at the top, then the includes |
| `lib/` | links, sprockets and gears, chain path, housing, worm gearbox, magazine, cap and top plate, column guide, enclosure, scissor stabiliser, assembly |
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
