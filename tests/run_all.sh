#!/usr/bin/env bash
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

failed=0
for t in tests/test_*.sh; do
  printf '== %s ==\n' "$t"
  if ! bash "$t"; then
    failed=1
  fi
done
exit "$failed"
