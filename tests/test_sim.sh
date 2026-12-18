#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
. tests/lib.sh

check "sim passes" bash demo/scripts/sim.sh
check "sim prints verdict" bash -c 'bash demo/scripts/sim.sh | grep -q "SIM PASS"'
check "sim under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/sim.sh
check "sim from another cwd" bash -c 'cd / && bash "$0"' "$PWD/demo/scripts/sim.sh"
check "sim leaves tree clean" bash -c 'before=$(find demo | sort); bash demo/scripts/sim.sh >/dev/null && [ "$before" = "$(find demo | sort)" ]'

finish
