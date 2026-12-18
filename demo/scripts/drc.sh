#!/usr/bin/env bash
# Full Sky130 DRC of the inverter layout with magic (batch, no display).
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
if [ -f /etc/profile.d/vlsi.sh ]; then
  . /etc/profile.d/vlsi.sh
fi
export PDK_ROOT=${PDK_ROOT:-/usr/local/share/pdk}
export PDK=${PDK:-sky130A}
export PATH=/usr/local/bin:$PATH

layout=${1:-$root/demo/layout/inv.mag}
rcfile=$PDK_ROOT/$PDK/libs.tech/magic/$PDK.magicrc

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME=${HOME:-$work}

# Same sequence as the PDK's run_standard_drc.py: full rule deck, hierarchy
# expanded, violations read back with "drc listall why".
cat > "$work/drc.tcl" <<EOF
crashbackups stop
addpath [file dirname {$layout}]
load {$layout}
drc euclidean on
drc style drc(full)
drc on
select top cell
expand
drc check
drc catchup
set errs [drc listall why]
set n 0
foreach {why boxes} \$errs {
  puts "VIOLATION: \$why ([llength \$boxes]x)"
  incr n [llength \$boxes]
}
puts "DRC_COUNT \$n"
quit -noprompt
EOF

if ! (cd "$work" && magic -dnull -noconsole -rcfile "$rcfile" "$work/drc.tcl") \
    >"$work/magic.log" 2>&1; then
  tail -n 20 "$work/magic.log" >&2
fi
count=$(awk '$1 == "DRC_COUNT" { print $2 }' "$work/magic.log")
if [ -z "$count" ]; then
  tail -n 20 "$work/magic.log" >&2
  echo "DRC FAIL: magic did not complete the check"
  exit 1
fi

grep '^VIOLATION:' "$work/magic.log" || true
echo "DRC violations: $count"
if [ "$count" -eq 0 ]; then
  echo "DRC PASS"
else
  echo "DRC FAIL"
  exit 1
fi
