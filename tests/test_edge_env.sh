#!/usr/bin/env bash
# Independent edge tests: profile env contract + no CAD_ROOT/MAGIC_BIN
# pollution anywhere in hooks (tester-authored).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

check "profile exports exactly PDK_ROOT and PDK, correct values" \
  bash -c 'env -i /usr/bin/bash -c ". /etc/profile.d/vlsi.sh; [ \"\$PDK_ROOT\" = /usr/local/share/pdk ] && [ \"\$PDK\" = sky130A ] && [ \"\$(env | grep -c \"^PDK\")\" -eq 2 ]"'

check "profile file has exactly two export lines, nothing else" \
  bash -c 'expected="export PDK_ROOT=/usr/local/share/pdk
export PDK=sky130A"; [ "$(cat /etc/profile.d/vlsi.sh)" = "$expected" ]'

check "no CAD_ROOT or MAGIC_BIN anywhere in hooks" \
  bash -c '! grep -RInE "CAD_ROOT|MAGIC_BIN" .workshop/vlsi/hooks/'

check "no CAD_ROOT or MAGIC_BIN in profile" \
  bash -c '! grep -E "CAD_ROOT|MAGIC_BIN" /etc/profile.d/vlsi.sh'

check "hooks resolve repo root / work from any cwd" \
  bash -c 'cd /tmp && bash /project/.workshop/vlsi/hooks/check-health >/dev/null'

finish