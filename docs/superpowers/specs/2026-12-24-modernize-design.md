# Modernize the irssi role

**Date:** 2026-12-24
**Status:** Implemented in <https://github.com/michaelrigart/ansible-role-irssi/pull/1>
**Sign-off:** Michael, 2026-12-24: "I follow your recommendations"
**Size:** about 170 lines of non-test code, added plus deleted: `tasks/main.yml` (about 90),
`.github/workflows/ci.yml` (about 45), `meta`, `defaults`, `handlers` and `.ansible-lint` (about
35). Based on a throwaway prototype of the role that passed the checks below.

## Summary

- **Goal:** the role runs cleanly on ansible-core 2.21 and on Ubuntu 24.04 and Debian 13, and keeps
  its existing variables.
- **The bug this fixes:** the last step never copied `bitlbee.conf` and fails on every host.
- **Your choice 1:** that step becomes optional, through one new variable, `irssi_bitlbee_config`.
- **Your choice 2:** the role lists only Ubuntu 24.04 and Debian 13 as supported.
- **Your choice 3:** besides the syntax check and lint, CI runs the role for real, twice, on both.
- **Done when:** all of those checks are green on the PR.

## Mandate

- **Goal.** The role runs cleanly on current Ansible (ansible 14.2 / ansible-core 2.21) and current
  Ubuntu and Debian, and keeps its existing variables.
- **Done when.**
  1. On Ubuntu 24.04 and Debian 13 the role runs without a failed task, with its default variables
     and with every variable set, and a second run reports `changed=0`.
  2. `ansible-playbook --syntax-check` and `ansible-lint` (profile `production`) pass, and neither
     prints an Ansible deprecation warning.
  3. A GitHub Actions workflow runs items 1 and 2 on every PR, and it is green on this one.
- **May touch.** This repository only, on `feat/modernize`. No other repository, and never `master`.
- **Increments.** One.
- **Dependencies.** CI only; the role itself gets none. Each was looked up at its registry and is
  the intended project, with a release more than seven days old:
  - `ansible-core` 2.21.3, <https://pypi.org/project/ansible-core/2.21.3/>, 2026-08-10
  - `ansible-lint` 26.11.1, <https://pypi.org/project/ansible-lint/26.11.1/>, 2026-11-25
  - `actions/checkout` v7.0.1, <https://github.com/actions/checkout/releases/tag/v7.0.1>,
    2026-07-20, pinned to commit `3d3c42e5aac5ba805825da76410c181273ba90b1`
- **Pre-authorised actions.** None.
- **Decisions I expect to make without you.**
  1. The linter objects to something new: I fix the code. I skip a rule only where it is wrong for
     this role, and list it in the PR.
  2. CI fails where the local containers pass: I fix it on this branch, with a fresh review.
  3. GitHub Actions turns out to be disabled for the repository: that is a forge setting, so I park
     it for you with the exact step.
  4. A warning comes from ansible-core itself or one of its libraries, not from the role: I leave
     it and name it in the PR.

## Today

Measured on 2026-12-24 with ansible-core 2.21, in Ubuntu 24.04 and Debian 13 containers.

- The syntax check passes. `ansible-lint` reports 20 failures and 1 warning: short module names,
  `yes` booleans, task names, `categories` in the metadata.
- Installing packages, creating directories, copying files and linking autorun scripts all work and
  are idempotent on both systems.
- "copy bitblee.conf" fails on every run: `src option requires state to be 'link' or 'hard'`. It
  uses the `file` module where it needs `copy`, and it has no condition, so it also hits hosts that
  have no bitlbee.
- `irssi`, `irssi-scripts` and `bitlbee` exist in both systems' own archives. No PPA, key or extra
  collection is involved.
- `tests/test.yml` names the role as `../../ansible-role-irssi`, so in a checkout with any other
  folder name it tests a different copy of the role.

## Design

### Tasks

- Modules get their full names (`ansible.builtin.*`), booleans become `true`/`false`, task names
  start with a capital.
- Packages install in one `apt` call instead of one per package. It accepts what the loop accepted:
  a list, a nested list or a single name. An empty list still skips the step, cache update included.
- `with_subelements` becomes `loop` over the same `subelements` lookup, called with `query`, with a
  label so the output shows the path instead of the whole item. The shape of the variables does not
  change.
- The bitlbee step becomes `ansible.builtin.copy` with `src: "{{ irssi_bitlbee_config }}"` to
  `/etc/bitlbee/bitlbee.conf`, owner `root`, group `bitlbee`, mode `0640`, only when the variable is
  not empty. It notifies the restart handler, which is now named "Restart bitlbee" and still listens
  to `irssi_restart_bitlbee`, so a playbook that notifies the old name keeps working.

### Changes a user of the role can see

These also go in the README.

1. **New variable `irssi_bitlbee_config`**, default `""`: the file to install as `bitlbee.conf`,
   looked up like any `copy` source. Empty skips the step. The role does not install bitlbee by
   itself: whoever sets the variable adds `bitlbee` to `irssi_packages`, which also creates the
   `bitlbee` group the file needs.
2. **Supported versions:** Ubuntu 24.04, Debian 13 and ansible-core 2.21 or newer, where the
   metadata used to claim all versions and Ansible 2.2.

`irssi_packages`, `irssi_config_directories`, `irssi_config_files` and `irssi_autorun_files` keep
their names, shapes and defaults.

### Metadata

`galaxy_tags` replaces `categories`, `min_ansible_version` is the string `"2.21"`, and the platforms
are `noble` and `trixie`. `role_name: irssi` and `namespace: michaelrigart` make lint independent of
the checkout's folder name. The license stays as written.

### Tests

- `tests/roles/irssi` is a symlink to the repository root, so the playbooks always test the checkout
  they are in.
- `tests/test.yml` runs the role with its defaults, then asserts that `irssi` and `irssi-scripts`
  are installed.
- `tests/full.yml` sets every variable, bitlbee included, from small files in `tests/files/`, then
  asserts the result of each step: the packages are installed; the directory has the expected owner
  and mode; the config file and `bitlbee.conf` have the expected owner, mode and the same checksum
  as their test file; the autorun link points at its script.
- `tests/converge.sh` runs one playbook twice and fails on a failed task, on an Ansible deprecation
  warning, or when the second run does not report `changed=0`. CI and a local container use the same
  script.
- `.ansible-lint` sets the profile to `production`, so a local run and CI apply the same rules.

### Workflow

`.github/workflows/ci.yml` runs on `pull_request` with read-only permissions and two jobs:

- **lint:** the syntax check of both playbooks, then `ansible-lint`. Either one fails the job when
  it prints an Ansible deprecation warning, also when it exits successfully.
- **converge:** a matrix of the `ubuntu:24.04` and `debian:13` containers. Each installs
  ansible-core in a virtual environment, creates the test user and runs `tests/converge.sh` for both
  playbooks.

The versions of ansible-core and ansible-lint are set once, at the top of the workflow.

## Approaches considered

- **Bitlbee:** an optional step (chosen); removing the step and handler, which drops a feature the
  role was meant to have; always copying, which fails on every host without bitlbee.
- **Running the role in CI:** plain containers and a short script (chosen); Molecule, which adds
  dependencies and configuration for the same two runs; no real run, which would have missed the
  bitlbee bug.

## Out of scope

- Ubuntu 26.04 and older Ubuntu or Debian releases.
- The owner of the autorun links, which stay `root` as today.
- Publishing to Ansible Galaxy, and requiring CI before a merge (a forge setting).

## Risks

- **The containers have no systemd,** so CI restarts bitlbee through its init script. The prototype
  was also run once in a Debian 13 container with systemd: the handler ran and bitlbee was active
  afterwards. The final code gets the same one-off check before the PR.
- **ansible-core 2.21.3 can print a `CryptographyDeprecationWarning`** from one of its own Python
  libraries. It is not about the role, so the checks look only for Ansible's own
  `[DEPRECATION WARNING]`.

## Decisions made without you

1. **How the nested loops are written.** The signed text used the `subelements` filter. Review of the
   plan showed that it fails on a list entry marked `skipped: true`, which the role accepts today.
   Options: the filter plus an extra condition, keeping `with_subelements`, or `loop` over the same
   lookup through `query`. Taken: `query`, because it behaves exactly as now. To reverse it, change
   the three `loop` lines in `tasks/main.yml`.
