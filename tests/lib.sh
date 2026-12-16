#!/usr/bin/env bash
# Shared test helpers: check "<desc>" <cmd...> and finish.

if [ -f /etc/profile.d/vlsi.sh ]; then
  . /etc/profile.d/vlsi.sh
fi

TESTS_RUN=0
TESTS_FAILED=0

check() {
  local desc=$1
  shift
  local out
  TESTS_RUN=$((TESTS_RUN + 1))
  if out=$("$@" 2>&1); then
    printf 'PASS: %s\n' "$desc"
  else
    printf 'FAIL: %s\n' "$desc"
    if [ -n "$out" ]; then
      printf '%s\n' "$out" | sed 's/^/  /'
    fi
    TESTS_FAILED=$((TESTS_FAILED + 1))
  fi
}

finish() {
  printf '%d tests, %d failed\n' "$TESTS_RUN" "$TESTS_FAILED"
  if [ "$TESTS_FAILED" -gt 0 ]; then
    exit 1
  fi
  exit 0
}
