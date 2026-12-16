#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

for tool in xschem magic gaw; do
  check "$tool starts under Xvfb" bash -c "timeout -s KILL 8 xvfb-run -a $tool >/dev/null 2>&1; rc=\$?; [ \$rc -eq 124 ] || [ \$rc -eq 137 ]"
done

finish
