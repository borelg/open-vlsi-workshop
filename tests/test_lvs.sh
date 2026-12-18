#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
. tests/lib.sh

check "lvs matches" bash demo/scripts/lvs.sh
check "lvs verdict" bash -c 'bash demo/scripts/lvs.sh | grep -q "LVS PASS"'
check "lvs under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/lvs.sh
check "lvs leaves tree clean" bash -c 'before=$(find demo | sort); bash demo/scripts/lvs.sh >/dev/null && [ "$before" = "$(find demo | sort)" ]'

# Negative control: short the input to the output in metal1; LVS must fail.
shorted_layout() {
  local d
  d=$(mktemp -d)
  cp demo/layout/*.mag "$d/"
  sed -i 's/^<< end >>$/<< metal1 >>\nrect 29 260 100 290\n<< end >>/' "$d/inv.mag"
  out=$(bash demo/scripts/lvs.sh "$d/inv.mag" 2>&1)
  rc=$?
  rm -rf "$d"
  [ "$rc" -ne 0 ] && printf '%s\n' "$out" | grep -q "LVS FAIL"
}
check "lvs catches a planted short" shorted_layout

check "check action chain" bash -c 'bash demo/scripts/drc.sh && bash demo/scripts/lvs.sh && bash demo/scripts/sim.sh'

finish
