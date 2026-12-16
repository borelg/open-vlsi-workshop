#!/usr/bin/env bash
# Regression test: setup-base must heal a dangling /usr/local/bin/netgen
# symlink instead of aborting on "File exists" (Task 1 review fix round).
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

HOOK=.workshop/vlsi/hooks/setup-base
cleanup() {
  if [ -L /usr/local/bin/netgen ] && [ ! -e /usr/local/bin/netgen ]; then
    sudo ln -sfn /usr/bin/netgen-lvs /usr/local/bin/netgen
  fi
}
trap cleanup EXIT

sudo ln -sfn /nonexistent-netgen-target /usr/local/bin/netgen
check "setup-base heals dangling netgen symlink" sudo bash "$HOOK"
check "netgen alias valid after heal" test -e /usr/local/bin/netgen

finish
