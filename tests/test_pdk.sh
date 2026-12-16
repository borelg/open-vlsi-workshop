#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

check "PDK dir" test -d /usr/local/share/pdk/sky130A
check "magic tech" test -d /usr/local/share/pdk/sky130A/libs.tech/magic
check "netgen tech" test -d /usr/local/share/pdk/sky130A/libs.tech/netgen
check "xschem tech" test -d /usr/local/share/pdk/sky130A/libs.tech/xschem
check "spice models" bash -c 'find /usr/local/share/pdk/sky130A/libs.tech -name "*.lib.spice" | grep -q .'
check "check-health passes" bash .workshop/vlsi/hooks/check-health
check "low-disk refused" bash -c 'out=$(VLSI_MIN_FREE_GB=999999 sudo -E bash .workshop/vlsi/hooks/setup-base 2>&1); rc=$?; [ "$rc" -ne 0 ] && printf "%s\n" "$out" | grep -qi "free"'
check "fallback logged on volare failure" bash -c 'sudo PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin VLSI_VOLARE_BIN=/bin/false timeout 120 bash .workshop/vlsi/hooks/setup-base 2>&1 | grep -q "falling back to source build"'
check "setup-base re-run skips PDK fetch" bash -c 'sudo bash .workshop/vlsi/hooks/setup-base 2>&1 | grep -q "PDK: .*already present"'

finish
