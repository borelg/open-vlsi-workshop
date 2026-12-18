#!/usr/bin/env bash
# LVS of the inverter: magic-extracted layout netlist vs xschem schematic
# netlist, compared by netgen with the Sky130 setup.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
if [ -f /etc/profile.d/vlsi.sh ]; then
  . /etc/profile.d/vlsi.sh
fi
export PDK_ROOT=${PDK_ROOT:-/usr/local/share/pdk}
export PDK=${PDK:-sky130A}
export PATH=/usr/local/bin:$PATH

layout=${1:-$root/demo/layout/inv.mag}
cell=$(basename "$layout" .mag)
tech=$PDK_ROOT/$PDK/libs.tech

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME=${HOME:-$work}

# Extraction writes .ext files next to the cells, so work on copies.
cp "$(dirname "$layout")"/*.mag "$work/"
cat > "$work/extract.tcl" <<EOF
crashbackups stop
load $cell
select top cell
extract all
ext2spice lvs
ext2spice -o layout.spice
quit -noprompt
EOF
if ! (cd "$work" && magic -dnull -noconsole -rcfile "$tech/magic/$PDK.magicrc" extract.tcl) \
    >"$work/magic.log" 2>&1 || [ ! -s "$work/layout.spice" ]; then
  tail -n 20 "$work/magic.log" >&2
  echo "LVS FAIL: magic extraction failed"
  exit 1
fi

if ! xschem -n -s -q -x --rcfile "$root/demo/xschemrc" \
    --tcl 'set lvs_netlist 1; set top_subckt 1' -o "$work" -N schematic.spice \
    "$root/demo/schematics/inv.sch" >"$work/xschem.log" 2>&1 \
    || [ ! -s "$work/schematic.spice" ]; then
  cat "$work/xschem.log" >&2
  echo "LVS FAIL: xschem netlisting failed"
  exit 1
fi

(cd "$work" && netgen -batch lvs "layout.spice $cell" "schematic.spice inv" \
  "$tech/netgen/${PDK}_setup.tcl" lvs.report) >"$work/netgen.log" 2>&1 || true
report=$work/lvs.report
if [ ! -s "$report" ]; then
  tail -n 20 "$work/netgen.log" >&2
  echo "LVS FAIL: netgen produced no report"
  exit 1
fi

# The last verdict line in the report is the top cell's.
verdict=$(grep -E "Circuits match|do not match" "$report" | tail -n 1 || true)
echo "netgen: ${verdict:-no verdict}"
if [ "$verdict" = "Circuits match uniquely." ] \
    && grep -q "Cell pin lists are equivalent." "$report" \
    && ! grep -q "do not match" "$report"; then
  echo "LVS PASS"
else
  grep -iE "mismatch|do not match|pins" "$report" | head -n 20 >&2 || true
  echo "LVS FAIL"
  exit 1
fi
