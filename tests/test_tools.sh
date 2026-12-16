#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

check "check-health passes" bash .workshop/vlsi/hooks/check-health
check "magic" command -v magic
check "xschem" command -v xschem
check "ngspice" command -v ngspice
check "netgen" command -v netgen
check "gaw" command -v gaw
check "profile env" test -f /etc/profile.d/vlsi.sh
check "profile exports PDK env" bash -c '. /etc/profile.d/vlsi.sh && [ "$PDK_ROOT" = /usr/local/share/pdk ] && [ "$PDK" = sky130A ]'
check "non-root refused" bash -c '! bash .workshop/vlsi/hooks/setup-base'
check "non-root refusal message" bash -c 'bash .workshop/vlsi/hooks/setup-base 2>&1 | grep -q "must run as root (workshop runs this hook automatically)"'
check "check-health lists missing tools" bash -c 'out=$(env PATH=/nonexistent /usr/bin/bash .workshop/vlsi/hooks/check-health 2>&1); rc=$?; [ "$rc" -ne 0 ] && printf "%s\n" "$out" | grep -q magic'
check "setup-base re-run under env -i" sudo env -i PATH=/usr/bin:/bin bash .workshop/vlsi/hooks/setup-base

finish
