#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEBIAN_FRONTEND=noninteractive ANSIBLE_DEPRECATION_WARNINGS=true
log=/tmp/ansible.log

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

apply() {
  /tmp/venv/bin/ansible-playbook -i tests/inventory "$1" 2>&1 | tee -a "$log"
}

apt-get -qq update
apt-get -qq install -y python3-apt python3-venv >/dev/null
python3 -m venv /tmp/venv
/tmp/venv/bin/pip -q install -c tests/requirements.txt ansible-core
useradd --create-home tester

for playbook in tests/test.yml tests/full.yml; do
  apply "$playbook" || fail "the first run of $playbook failed"
  second_run=$(apply "$playbook") || fail "the second run of $playbook failed"
  echo "$second_run"
  grep -q '^localhost .* changed=0 ' <<<"$second_run" || fail "the second run of $playbook changed something"
done

if grep -qF '[DEPRECATION WARNING]' "$log"; then
  fail "Ansible printed a deprecation warning"
fi
echo PASS
