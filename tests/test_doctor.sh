#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
. tests/lib.sh

check "doctor healthy headless" env -u DISPLAY -u WAYLAND_DISPLAY bash scripts/doctor.sh
check "doctor warns + hint" bash -c 'env -u DISPLAY -u WAYLAND_DISPLAY bash scripts/doctor.sh | grep -q "workshop connect open-vlsi-workshop/vlsi:desktop"'
check "doctor reports display when set" bash -c 'DISPLAY=:9 bash scripts/doctor.sh | grep -q "OK    DISPLAY=:9"'
check "doctor under env -i" env -i PATH=/usr/bin:/bin bash scripts/doctor.sh
check "doctor fails on missing PDK" bash -c '! PDK_ROOT=/nonexistent bash scripts/doctor.sh >/dev/null'
check "README journey" bash -c 'grep -q "workshop launch" README.md && grep -q "workshop connect open-vlsi-workshop/vlsi:desktop" README.md && grep -q "workshop run -- check" README.md'
check "WSL caveat" grep -qi wsl README.md
check "demo README covers sim, drc, lvs" bash -c 'for a in sim drc lvs; do grep -q "workshop run -- $a" demo/README.md || exit 1; done'

finish
