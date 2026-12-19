# Zip chain actuator

A parametric, 3D printable zip chain (rigid chain) actuator in OpenSCAD. Two
chains that each bend only one way are driven up through a housing by a pair
of geared sprockets. As the links straighten they hook into the opposite
chain, half a pitch out of step, and leave the housing as one rigid column.
Run the motor backwards and the column unzips into two flexible chains, which
wind into a flat coil on each side.

Built for a light globe drop: the globe sits in a cup on top of the column and
comes down as the column retracts.

**[Open the designer in your browser](https://davidwnek.github.io/rigid-chain-actuator/)**
to set the sizes, watch it move and download the STL files. Nothing to install.

![globe drop](preview/globe_drop.gif) ![zip close-up](preview/zip_closeup.gif)

This has been checked in software only. Nothing has been printed or load
tested yet, so treat the fits as starting points.

## Use it in the browser

The [designer](https://davidwnek.github.io/rigid-chain-actuator/) runs OpenSCAD
in the page. Change a setting and the model re-renders in about a second; the
column slider and Play move it without re-rendering. The right-hand panel
shows travel, the bill of materials and any warnings, and makes each STL (or
all of them as one zip) from the current settings. The address bar holds the
settings, so a link to the page is a link to your design.

## Use it in OpenSCAD

1. Open `zipchain.scad` in a recent OpenSCAD (2025 or later) and show the Customizer.
2. With `part` on `assembly`, drag `extend` to watch it zip. Tick `animate`
   and use View > Animate (FPS 20, Steps 100) to run it.
3. Change sizes. The console prints travel, the bill of materials and any
   warnings. Presets are in the Customizer's drop-down.
4. Check that nothing collides, then export:

```bash
python3 tools/check_fit.py
```

```bash
tools/export_stl.sh
```

Both take the same `-D name=value` overrides, or `-p zipchain.json -P "Tall 1 m"`.
The check sweeps the column through one pitch of travel and takes a few minutes.

## Where the stored chain goes

`storage` picks one of two layouts.

| | `coil` (default) | `straight` |
|---|---|---|
| Stored chain | winds into a flat spiral beside the column | runs straight out along rails |
| Width at the default sizes | about 0.53 m | about 1.6 m |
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
| `plate_cap`, `plate_cup` | 1 each | as exported |
| `plate_sprocket` | 2 | as exported |
| `plate_gear` | 2 | gear down, shaft up |
| `plate_pinion` | 1 | flat |
| `plate_side_drive`, `plate_side_plain`, `plate_cover` | 1 each | outer face down |
| `plate_magazine`, `plate_magazine_mirror` | 2 each | outer face down, groove up (163 x 190 mm) |
| `plate_rail` (straight storage only) | 4 per side | as exported, a U channel |

Link B is the mirror image of link A. One dimple on the face marks an A link,
two mark a B link. Nothing needs supports.

Hardware: 3 mm pins (dowel pins or cut rod) at the length the console prints,
M4 bolts and nuts, a NEMA 17 stepper with a 5 mm D shaft and four M3 x 8
screws, and wood screws to fix the unit to a board.

## Putting it together

1. Pin each chain: every pin presses into a fork and turns in the tongue.
   Pin the top link of each chain into the cap.
2. Lay the cover inside face up, screw the motor to its outside and push the
   pinion on the shaft. Drop both gears onto their stubs **with the two small
   timing holes pointing at each other**.
3. Lower the drive side plate over the gear shafts. Slide a sprocket onto each
   D key (they only fit one way).
4. Press a magazine plate into the dovetails at each end of the drive side
   plate, groove up. On the left end (chain A, seen from the plain side) that
   is a `plate_magazine`; on the other end a `plate_magazine_mirror`.
5. Lay the chains in: pin ends in the grooves, knuckles in the sprocket seats,
   tails wound into the spirals.
6. Close with the plain side plate and the other two magazine plates (each
   end takes one plate of each kind, so the pair mirror each other), and bolt
   through: the hub, the two posts and the foot of each magazine.
7. Screw the housing and the magazines to a board through their feet. The unit
   is narrow front to back and will tip over if it is not fixed down.

## Things to know

- Travel is roughly `(links_per_chain - 6) x pitch`.
- A magazine plate grows with the travel. The console warns when it is bigger
  than `bed_x` x `bed_y`; the "Tall 1 m" preset needs about 222 x 244 mm.
- The motor holds the column up only while it is powered, and there are no
  end stops. Set travel limits in whatever drives the stepper.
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
| `lib/` | links, sprocket and gears, chain path, housing, magazine, cap, assembly |
| `zipchain.json` | Customizer presets |
| `tools/check_fit.py` | collision sweep (Python standard library + `openscad`) |
| `tools/export_stl.sh` | exports every printable part to `stl/` |
| `index.html`, `web/` | the browser designer served by GitHub Pages |
| `web/vendor/openscad/` | the official OpenSCAD WebAssembly build (GPL, see its README) |

The browser designer has no build step. To run it locally, serve this folder
with any static web server, for example:

```bash
python3 -m http.server 8000
```
