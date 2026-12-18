#!/usr/bin/env bash
# Transient simulation of the Sky130 inverter testbench: netlist inv_tb.sch with
# xschem (batch), run ngspice, and check the output levels.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
if [ -f /etc/profile.d/vlsi.sh ]; then
  . /etc/profile.d/vlsi.sh
fi
export PDK_ROOT=${PDK_ROOT:-/usr/local/share/pdk}
export PDK=${PDK:-sky130A}

# Pass criteria (VDD = 1.8 V).
VOUT_HIGH_MIN=1.6
VOUT_LOW_MAX=0.2

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# xschem writes ~/.xschem on first run; keep that out of a missing/read-only HOME.
export HOME=${HOME:-$work}

if ! xschem -n -s -q -x --rcfile "$root/demo/xschemrc" -o "$work" -N inv_tb.spice \
    "$root/demo/schematics/inv_tb.sch" >"$work/xschem.log" 2>&1 \
    || [ ! -s "$work/inv_tb.spice" ]; then
  cat "$work/xschem.log" >&2
  echo "SIM FAIL: xschem netlisting failed"
  exit 1
fi

# ngspice reads .spiceinit from the working directory (sky130 needs hsa mode).
cp "$PDK_ROOT/$PDK/libs.tech/ngspice/spinit" "$work/.spiceinit"
if ! (cd "$work" && ngspice -b inv_tb.spice) >"$work/ngspice.log" 2>&1; then
  tail -n 30 "$work/ngspice.log" >&2
  echo "SIM FAIL: ngspice exited with an error"
  exit 1
fi

meas() {
  awk -v m="$1" '$1 == m && $2 == "=" { print $3; exit }' "$work/ngspice.log"
}
vhigh=$(meas vout_high)
vlow=$(meas vout_low)
if [ -z "$vhigh" ] || [ -z "$vlow" ]; then
  tail -n 30 "$work/ngspice.log" >&2
  echo "SIM FAIL: measurements missing"
  exit 1
fi

echo "vout_high = $vhigh V (in = 0, need >= $VOUT_HIGH_MIN V)"
echo "vout_low  = $vlow V (in = 1.8 V, need <= $VOUT_LOW_MAX V)"
if awk -v h="$vhigh" -v l="$vlow" -v hmin="$VOUT_HIGH_MIN" -v lmax="$VOUT_LOW_MAX" \
    'BEGIN { exit !(h + 0 >= hmin && l + 0 <= lmax) }'; then
  echo "SIM PASS"
else
  echo "SIM FAIL"
  exit 1
fi
