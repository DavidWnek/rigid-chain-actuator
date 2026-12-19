#!/bin/sh
# Export every printable part to ./stl.  Extra arguments go to OpenSCAD, e.g.
#   tools/export_stl.sh -D pitch=30 -D chain_gap=30
#   tools/export_stl.sh -p zipchain.json -P "Tall 1 m"
set -e
cd "$(dirname "$0")/.."
OPENSCAD=$(command -v openscad || echo /Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD)
mkdir -p stl
rm -f stl/*.stl
# the stored chain needs either magazine plates or rails, depending on "storage"
if "$OPENSCAD" -o stl/.report.echo -D 'part="none"' "$@" zipchain.scad >/dev/null 2>&1 && grep -q "storage: coiled" stl/.report.echo; then
    store="magazine magazine_mirror"
else
    store="rail"
fi
rm -f stl/.report.echo
for part in link_A link_B links_A links_B sprocket gear pinion side_drive side_plain cover cap cup $store; do
    echo "exporting $part"
    "$OPENSCAD" -o "stl/$part.stl" --export-format binstl -D "part=\"plate_$part\"" "$@" zipchain.scad 2>&1 | grep -E "WARNING|ERROR|plate holds" || true
done
echo "done: $(ls stl | wc -l | tr -d ' ') files in ./stl"
