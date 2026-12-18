#!/usr/bin/env bash
# Environment report: tool versions, PDK, display. Exit status reflects tools
# and PDK only; a missing display is a warning (headless use still works).
set -uo pipefail

# An explicit PDK_ROOT/PDK in the caller's environment wins over the profile.
want_root=${PDK_ROOT:-}
want_pdk=${PDK:-}
if [ -f /etc/profile.d/vlsi.sh ]; then
  . /etc/profile.d/vlsi.sh
fi
PDK_ROOT=${want_root:-${PDK_ROOT:-/usr/local/share/pdk}}
PDK=${want_pdk:-${PDK:-sky130A}}
export PATH=/usr/local/bin:$PATH
export HOME=${HOME:-/tmp}

CONNECT_HINT="workshop connect open-vlsi-workshop/vlsi:desktop"
MAGIC_MIN=8.3.411
errors=0

ok()   { printf '  OK    %s\n' "$*"; }
warn() { printf '  WARN  %s\n' "$*"; }
err()  { printf '  ERROR %s\n' "$*"; errors=$((errors + 1)); }

version_of() {
  case $1 in
    magic)   magic --version 2>/dev/null | head -n 1 ;;
    xschem)  xschem --version 2>/dev/null | grep -o 'V[0-9.]*' | head -n 1 ;;
    ngspice) ngspice --version 2>/dev/null | grep -o 'ngspice-[0-9.]*' | head -n 1 ;;
    netgen)  dpkg-query -W -f '${Version}' netgen-lvs 2>/dev/null ;;
    gaw)     cat /usr/local/src/xschem-gaw/.workshop-gaw-pin 2>/dev/null | cut -c1-12 ;;
  esac
}

echo "Tools"
for tool in magic xschem ngspice netgen gaw; do
  if path=$(command -v "$tool"); then
    ok "$tool $(version_of "$tool") ($path)"
  else
    err "$tool not found (re-run setup: workshop refresh)"
  fi
done
if command -v magic >/dev/null; then
  v=$(magic --version 2>/dev/null | head -n 1)
  if [ "$(printf '%s\n%s\n' "$v" "$MAGIC_MIN" | sort -V | head -n 1)" != "$MAGIC_MIN" ]; then
    err "magic $v is older than $MAGIC_MIN, which the $PDK techfile requires"
  fi
fi

echo "PDK"
if [ -d "$PDK_ROOT/$PDK/libs.tech" ]; then
  ok "$PDK at $PDK_ROOT/$PDK"
  for sub in magic netgen xschem ngspice; do
    if [ -d "$PDK_ROOT/$PDK/libs.tech/$sub" ]; then
      ok "libs.tech/$sub"
    else
      err "libs.tech/$sub missing"
    fi
  done
else
  err "$PDK not found at $PDK_ROOT/$PDK (re-run setup: workshop refresh)"
fi

echo "Display"
if [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${DISPLAY:-}" ]; then
  ok "DISPLAY=${DISPLAY:-unset} WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset}"
else
  warn "no display: GUI tools (xschem, magic, gaw) cannot open windows"
  warn "on the host, run: $CONNECT_HINT"
  warn "headless actions (sim, drc, lvs, check) work without it"
fi

echo
if [ "$errors" -eq 0 ]; then
  echo "DOCTOR OK"
else
  echo "DOCTOR FAIL: $errors problem(s)"
  exit 1
fi
