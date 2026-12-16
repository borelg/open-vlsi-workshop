#!/usr/bin/env bash
# Independent edge tests: check-health negative paths (tester-authored).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

HOOK=.workshop/vlsi/hooks/check-health
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# Build a shim dir holding bash + every tool EXCEPT the one named.
make_shim() {
  local exclude=$1 dir=$2 tool path
  mkdir -p "$dir"
  ln -s /usr/bin/bash "$dir/bash"
  for tool in magic xschem ngspice netgen gaw; do
    [ "$tool" = "$exclude" ] && continue
    path=$(command -v "$tool") || return 1
    ln -s "$path" "$dir/$tool"
  done
}

# 1. Each single missing tool: non-zero exit, stderr names exactly that tool.
for tool in magic xschem ngspice netgen gaw; do
  shim="$WORK/shim-$tool"
  make_shim "$tool" "$shim"
  check "health fails when only $tool missing (exit code)" \
    bash -c "env PATH='$shim' /usr/bin/bash '$HOOK' >/dev/null 2>&1; [ \$? -ne 0 ]"
  check "health names missing $tool exactly" \
    bash -c "err=\$(env PATH='$shim' /usr/bin/bash '$HOOK' 2>&1 >/dev/null); [ \"\$err\" = 'missing tools: $tool' ]"
done

# 2. Empty PATH: all five tools named.
check "health with empty PATH lists all five" \
  bash -c "err=\$(env PATH= /usr/bin/bash '$HOOK' 2>&1 >/dev/null); rc=\$?; [ \$rc -ne 0 ] && [ \"\$err\" = 'missing tools: magic xschem ngspice netgen gaw' ]"

# 3. Healthy path still exit 0 and prints success line.
check "health exit 0 when all present" bash "$HOOK"
check "health success line" bash -c "bash '$HOOK' | grep -q 'all tools present'"

# 4. check-health must work as non-root (we are uid 1000).
check "health runs as non-root" bash -c "[ \"\$(id -u)\" -ne 0 ] && bash '$HOOK'"

finish