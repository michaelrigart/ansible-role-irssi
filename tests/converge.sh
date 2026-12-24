#!/usr/bin/env bash
# Run a playbook twice; fail when a run fails or the second one changes anything.
set -euo pipefail

playbook=$1
log=$(mktemp "${TMPDIR:-/tmp}/ansible-role-irssi.XXXXXX")
trap 'rm -f "$log"' EXIT

tests/strict.sh ansible-playbook -i tests/inventory "$playbook"
tests/strict.sh ansible-playbook -i tests/inventory "$playbook" | tee "$log"

if ! grep -qE '^localhost .* changed=0 ' "$log"; then
  echo "error: the second run of $playbook changed something" >&2
  exit 1
fi
