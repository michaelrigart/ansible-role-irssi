#!/usr/bin/env bash
# Run a command; fail when it fails or prints an Ansible deprecation warning.
set -euo pipefail

log=$(mktemp "${TMPDIR:-/tmp}/ansible-role-irssi.XXXXXX")
trap 'rm -f "$log"' EXIT

"$@" 2>&1 | tee "$log"

if grep -qF '[DEPRECATION WARNING]' "$log"; then
  echo "error: deprecation warning in the output of: $*" >&2
  exit 1
fi
