#!/usr/bin/env bash
# Independent edge tests: setup-base root guard, no partial changes,
# idempotency (pin marker + binary mtime), env -i robustness (tester-authored).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

HOOK=.workshop/vlsi/hooks/setup-base
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
MSG='must run as root (workshop runs this hook automatically)'

# --- Non-root refusal: exact message, exit 1, stderr only ---
check "non-root exit code is exactly 1" \
  bash -c "bash '$HOOK' >/dev/null 2>&1; [ \$? -eq 1 ]"
check "non-root message exact on stderr, stdout empty" \
  bash -c "out=\$(bash '$HOOK' 2>'$WORK/err'); rc=\$?; [ \$rc -eq 1 ] && [ -z \"\$out\" ] && [ \"\$(cat '$WORK/err')\" = '$MSG' ]"

# --- No partial changes: trap apt-get/git; refusal must happen BEFORE them ---
mkdir -p "$WORK/trap"
for cmd in apt-get git; do
  printf '#!/bin/sh\necho CALLED >> "%s/calls"\nexit 0\n' "$WORK" > "$WORK/trap/$cmd"
  chmod +x "$WORK/trap/$cmd"
done
prof_mtime_before=$(stat -c %Y /etc/profile.d/vlsi.sh)
check "non-root run never invokes apt-get or git" \
  bash -c "PATH='$WORK/trap':\$PATH bash '$HOOK' >/dev/null 2>&1; [ ! -f '$WORK/calls' ]"
check "non-root run leaves profile untouched" \
  bash -c "[ \"\$(stat -c %Y /etc/profile.d/vlsi.sh)\" = '$prof_mtime_before' ]"

# --- Idempotency: two root runs, GAW must not rebuild ---
pin_ref=$(sed -n 's/^GAW_REF=//p' "$HOOK")
check "hook records a 40-char pinned GAW ref" \
  bash -c "[ ${#pin_ref} -eq 40 ]"
check "pin marker matches hook GAW_REF" \
  bash -c "[ \"\$(cat /usr/local/src/xschem-gaw/.workshop-gaw-pin)\" = '$pin_ref' ]"
check "source checkout HEAD equals pin" \
  bash -c "[ \"\$(sudo git -C /usr/local/src/xschem-gaw rev-parse HEAD)\" = '$pin_ref' ]"

mtime_before=$(stat -c %Y /usr/local/bin/gaw)
check "root run 1 succeeds" bash -c "sudo bash '$HOOK' >'$WORK/run1.log' 2>&1"
check "root run 2 succeeds" bash -c "sudo bash '$HOOK' >'$WORK/run2.log' 2>&1"
check "run 2 skips GAW rebuild (log line)" grep -q "skipping rebuild" "$WORK/run2.log"
check "run 2 does not re-run make install" \
  bash -c "! grep -q 'make install' '$WORK/run2.log'"
check "gaw binary mtime unchanged across re-runs" \
  bash -c "[ \"\$(stat -c %Y /usr/local/bin/gaw)\" = '$mtime_before' ]"
check "suite tools still healthy after re-runs" bash .workshop/vlsi/hooks/check-health

# --- env -i robustness ---
check "env -i PATH=/usr/bin:/bin root run exits 0" \
  bash -c "sudo env -i PATH=/usr/bin:/bin bash '$HOOK' >'$WORK/envi.log' 2>&1"

finish