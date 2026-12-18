#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
. tests/lib.sh

check "magic is new enough for sky130A (>= 8.3.411)" bash -c \
  'v=$(PATH=/usr/local/bin:$PATH magic --version); [ "$(printf "%s\n8.3.411\n" "$v" | sort -V | head -n1)" = 8.3.411 ]'
check "drc clean" bash demo/scripts/drc.sh
check "drc verdict" bash -c 'bash demo/scripts/drc.sh | grep -q "DRC PASS"'
check "drc under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/drc.sh
check "drc leaves tree clean" bash -c 'before=$(find demo | sort); bash demo/scripts/drc.sh >/dev/null && [ "$before" = "$(find demo | sort)" ]'

# Negative control: a layout with a deliberate metal1 sliver must fail.
bad_layout() {
  local d
  d=$(mktemp -d)
  cp demo/layout/*.mag "$d/"
  sed -i 's/^<< end >>$/<< metal1 >>\nrect 400 0 410 200\n<< end >>/' "$d/inv.mag"
  out=$(bash demo/scripts/drc.sh "$d/inv.mag" 2>&1)
  rc=$?
  rm -rf "$d"
  [ "$rc" -ne 0 ] && printf '%s\n' "$out" | grep -q "DRC FAIL" && printf '%s\n' "$out" | grep -q "met1"
}
check "drc catches a planted violation" bad_layout

finish
