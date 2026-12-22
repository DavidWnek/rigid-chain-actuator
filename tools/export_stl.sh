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

parts="link_A link_B links_A links_B sprocket gear spacers"
if [ "$(value worm)" = 1 ]; then parts="$parts worm worm_wheel gearbox"; else parts="$parts pinion"; fi
[ "$(value catch)" = 1 ] && parts="$parts catch catch_case"
parts="$parts cap top"
# the stored chain needs either magazine plates or rails, depending on "storage"
[ "$(value coil)" = 1 ] || parts="$parts rail"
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
# the big flat plates: one file each, or one per tile when they are cut to fit the bed
export_tiles() {   # part, number of tiles, extra OpenSCAD arguments
    part=$1; n=${2:-1}; shift 2
    if [ "$n" -le 1 ]; then export_part "$part" "$part" "$@"; return; fi
    t=0
    while [ "$t" -lt "$n" ]; do
        export_part "$part" "${part}_tile_$t" "$@" -D "tile=$t"
        t=$((t + 1))
    done
}
export_tiles side_drive "$(value side_tiles)" "$@"
export_tiles side_plain "$(value side_tiles)" "$@"
export_tiles cover "$(value cover_tiles)" "$@"
if [ "$(value coil)" = 1 ]; then
    export_tiles magazine "$(value mag_tiles)" "$@"
    export_tiles magazine_mirror "$(value mag_tiles)" "$@"
fi
# one file per roof tile; the report says which ones are the same
if [ "$(value enc)" = 1 ]; then
    k=0
    while [ "$k" -lt "$(value roof_tiles)" ]; do
        export_part enc_roof "enc_roof_$k" "$@" -D "enc_tile=$k"
        k=$((k + 1))
    done
fi
echo "done: $(ls stl | wc -l | tr -d ' ') files in ./stl"
