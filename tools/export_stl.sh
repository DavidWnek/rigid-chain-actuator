#!/bin/sh
# Export every printable part to ./stl.  Extra arguments go to OpenSCAD, e.g.
#   tools/export_stl.sh -D pitch=30 -D chain_gap=30
#   tools/export_stl.sh -p zipchain.json -P "Tall 1 m"
set -e
cd "$(dirname "$0")/.."
OPENSCAD=$(command -v openscad || echo /Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD)
mkdir -p stl
rm -f stl/*.stl
# the first line of the report says which options this design uses
"$OPENSCAD" -o stl/.report.echo -D 'part="none"' "$@" zipchain.scad >/dev/null 2>&1 || true
info=$(grep -m1 'pitch=' stl/.report.echo || true)
rm -f stl/.report.echo
value() { echo "$info" | sed -n "s/.* $1=\([0-9]*\).*/\1/p"; }
[ -n "$info" ] || { echo "OpenSCAD could not evaluate the design"; exit 1; }

parts="link_A link_B links_A links_B pin pins sprocket gear"
if [ "$(value worm)" = 1 ]; then parts="$parts worm worm_wheel gearbox"; else parts="$parts pinion"; fi
[ "$(value knob)" = 1 ] && parts="$parts knob"
parts="$parts side_drive side_plain cover cap top"
[ "$(value guide)" = 1 ] && parts="$parts guide"
# the stored chain needs either magazine plates or rails, depending on "storage"
if [ "$(value coil)" = 1 ]; then parts="$parts magazine magazine_mirror"; else parts="$parts rail"; fi
[ "$(value scissor)" = 1 ] && parts="$parts sc_arm sc_arms sc_rail sc_leg sc_block sc_foot sc_bridge sc_spacers"
if [ "$(value enc)" = 1 ]; then
    parts="$parts enc_side enc_end enc_corners enc_feet"
    [ "$(value joins)" -gt 0 ] && parts="$parts enc_joins"
fi

export_part() {   # part, file, extra OpenSCAD arguments
    part=$1; file=$2; shift 2
    echo "exporting $file"
    "$OPENSCAD" -o "stl/$file.stl" --export-format binstl -D "part=\"plate_$part\"" "$@" zipchain.scad 2>&1 | grep -E "WARNING|ERROR|plate holds" || true
}
for part in $parts; do export_part "$part" "$part" "$@"; done
# one file per roof tile; the report says which ones are the same
if [ "$(value enc)" = 1 ]; then
    k=0
    while [ "$k" -lt "$(value roof_tiles)" ]; do
        export_part enc_roof "enc_roof_$k" "$@" -D "enc_tile=$k"
        k=$((k + 1))
    done
fi
echo "done: $(ls stl | wc -l | tr -d ' ') files in ./stl"
