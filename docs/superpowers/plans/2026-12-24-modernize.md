# Modernize the irssi role: implementation plan

**Status:** Completed on 2026-12-24. Do not run it again.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this
> plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the role runs cleanly on ansible-core 2.21, Ubuntu 24.04 and Debian 13, and CI proves it
on every PR.

**Architecture:** two test playbooks and two small scripts come first and fail on today's role. The
role files are then rewritten until they pass, and the workflow runs the same scripts.

**Tech Stack:** ansible-core, ansible-lint, bash, GitHub Actions, Docker for local runs.

**Spec:** `docs/superpowers/specs/2026-12-24-modernize-design.md`

## Global Constraints

- Only these versions: `ansible-core` 2.21.3, `ansible-lint` 26.11.1, `actions/checkout` pinned to
  `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1). No collections and no other action.
- `irssi_packages`, `irssi_config_directories`, `irssi_config_files` and `irssi_autorun_files` keep
  their names, shapes and defaults.
- Warning checks look for the literal text `[DEPRECATION WARNING]` and nothing else.
- Push only `feat/modernize`, never `master`.

## Review Focus

- `irssi_packages: []` on a host with its own packages: the step is skipped, no cache update (Task 1,
  step 5).
- `irssi_packages` as a nested list: installed as if flat (Task 1, `tests/full.yml`).
- An entry marked `skipped: true` in one of the three nested lists: passed over (Task 1,
  `tests/full.yml`).
- A playbook that notifies the old handler name `irssi_restart_bitlbee`: bitlbee restarts (Task 1,
  step 5).
- A checkout folder that is not called `ansible-role-irssi`: the tests use this checkout, and lint
  passes (Task 1, steps 2 and 6, run from this folder).
- A host with systemd: the restart handler works and bitlbee is active (Task 1, step 5).

## Local test images

Built once from a scratch Dockerfile outside the repository, for `ubuntu:24.04` and `debian:13`:
`python3-venv`, `python3-apt`, ansible-core 2.21.3 in a virtual environment on `PATH`, and a user
`tester` with a home directory. Runs mount the checkout read-only at `/work`:
`docker run --rm -v <checkout>:/work:ro -w /work <image> tests/converge.sh tests/<playbook>.yml`

---

### Task 1: Tests and the role itself

**Depends on:** nothing

**Files:**
- Create: `tests/strict.sh`, `tests/converge.sh`, `tests/full.yml`, `tests/roles/irssi` (symlink to
  `../..`), `tests/files/config`, `tests/files/scripts/hello.pl`, `tests/files/bitlbee.conf`,
  `.ansible-lint`
- Modify: `tests/test.yml`, `tests/inventory`, `tasks/main.yml`, `defaults/main.yml`,
  `handlers/main.yml`, `meta/main.yml`

**Interfaces:**
- Produces: `tests/strict.sh <command> [args]`, which shows the command's output and fails when the
  command fails or prints `[DEPRECATION WARNING]`; `tests/converge.sh <playbook>`, run from the
  repository root; both playbooks run against `tests/inventory`; `tests/full.yml` needs the user
  `tester`.

- [x] **Step 1: Write the tests.**
  - `tests/inventory`: `localhost ansible_connection=local`.
  - `tests/converge.sh` runs the playbook twice through `tests/strict.sh` and fails unless the second
    recap says `changed=0`.
  - `tests/test.yml`: `role: irssi`, no variables. `post_tasks` gather `package_facts` and assert
    that `irssi` and `irssi-scripts` are in `ansible_facts.packages`.
  - `tests/full.yml`: `irssi_packages: [irssi, [irssi-scripts, bitlbee]]`, so that bitlbee, which
    the default run does not install, sits in the nested part; directories `.irssi` `0700`,
    `.irssi/scripts` `0755` and `.irssi/scripts/autorun` `0755` under `/home/tester`; files `config`
    `0640` and `scripts/hello.pl` `0644` under `/home/tester/.irssi`; autorun file `hello.pl`;
    `irssi_bitlbee_config: bitlbee.conf`. The three nested lists also hold a `skipped: true` entry.
    `post_tasks` assert:
    - the three packages are installed;
    - `/home/tester/.irssi` is `tester:tester` `0700`, the other two directories `tester:tester`
      `0755`;
    - `/home/tester/.irssi/config` is `tester:tester` `0640`, `/home/tester/.irssi/scripts/hello.pl`
      is `tester:tester` `0644` and `/etc/bitlbee/bitlbee.conf` is `root:bitlbee` `0640`, each a
      regular file with the SHA-1 of its file in `tests/files/`;
    - `/home/tester/.irssi/scripts/autorun/hello.pl` is a link to
      `/home/tester/.irssi/scripts/hello.pl`.
  - `tests/files/bitlbee.conf` is a valid config: `[settings]` with `User = bitlbee` and
    `RunMode = ForkDaemon`, and an empty `[defaults]`.
- [x] **Step 2: See them fail on today's role,** both playbooks on both images. Expected: exit code
  not 0, with `src option requires state to be 'link' or 'hard'`.
- [x] **Step 3: Rewrite the role** as the spec's Tasks and Metadata sections say.
  - Package step: `name: "{{ [irssi_packages] | flatten }}"`, with the quoted condition
    `when: "[irssi_packages] | flatten | length > 0"`; cache settings unchanged.
  - Loops: `loop: "{{ query('ansible.builtin.subelements', <variable>, '<key>') }}"`, labelled with
    the destination path.
  - Bitlbee step: `when: irssi_bitlbee_config | length > 0`, `notify: Restart bitlbee`.
  - Handler: `name: Restart bitlbee`, `listen: irssi_restart_bitlbee`.
  - `defaults/main.yml` gains `irssi_bitlbee_config: ""`.
  - `.ansible-lint`: `profile: production` and `offline: true`.
- [x] **Step 4: See them pass,** both playbooks on both images. Expected: exit code 0 and
  `changed=0` in the second recap.
- [x] **Step 5: Check by hand, once, in a container:** `irssi_packages: []` shows the package step
  as skipped; a task that notifies `irssi_restart_bitlbee` runs the handler; in a Debian 13 container
  with systemd, `tests/converge.sh tests/full.yml` passes and `systemctl is-active bitlbee` says
  `active`.
- [x] **Step 6: Lint.** `tests/strict.sh ansible-playbook -i tests/inventory --syntax-check
  tests/test.yml tests/full.yml` and `tests/strict.sh ansible-lint` both exit 0, with 0 failures and
  0 warnings.
- [x] **Step 7: Prove that the checks can fail,** restoring each change afterwards:
  - the bitlbee step only sets owner and mode: `tests/full.yml` fails on the checksum;
  - the package step drops the nested part: `tests/full.yml` fails on bitlbee;
  - `irssi_packages` defaults to `[]`: `tests/test.yml` fails on the missing package;
  - a task with `changed_when: true`: `tests/converge.sh` fails on the second run;
  - `tests/strict.sh echo '[DEPRECATION WARNING]: x'` exits 1.
- [x] **Step 8: Commit** as `Make the role run on current Ansible, Ubuntu and Debian`, with the
  trailer `Bug-introduced-by: 10ccf25` (full commit id) for the bitlbee step.

### Task 2: Workflow

**Depends on:** Task 1 (`tests/strict.sh`, `tests/converge.sh`, both playbooks)

**Files:**
- Create: `.github/workflows/ci.yml`

- [x] **Step 1: Write the workflow** as the spec's Workflow section says: `on: pull_request`,
  `permissions: contents: read`, the two versions in a top-level `env`, `shell: bash` as the default,
  both jobs on `ubuntu-24.04`.
  - `lint`: check out, install both packages in a virtual environment, then the two commands of
    Task 1, step 6.
  - `converge`: matrix `image: ["ubuntu:24.04", "debian:13"]`, `fail-fast: false`,
    `container: ${{ matrix.image }}`; install `python3-venv` and `python3-apt`, check out, install
    ansible-core in a virtual environment, `useradd --create-home tester`, then
    `tests/converge.sh` for `tests/test.yml` and for `tests/full.yml`, each in its own step.
- [x] **Step 2: Lint again.** `ansible-lint` still reports 0 failures and 0 warnings with the
  workflow in place.
- [x] **Step 3: Run the converge steps locally** in fresh `ubuntu:24.04` and `debian:13` containers,
  with the workflow's own commands. Expected: exit code 0.
- [x] **Step 4: Commit** as `Run syntax check, lint and the role itself on every PR`.

### Task 3: README

**Depends on:** Task 1 (the variable and versions it describes)

**Files:**
- Modify: `README.md`

- [x] **Step 1: Update the README.** Add a Requirements section (Ubuntu 24.04, Debian 13,
  ansible-core 2.21 or newer); describe `irssi_bitlbee_config` with an example that also adds
  `bitlbee` to `irssi_packages`; add an "Upgrading" section with the spec's two visible changes; add
  a Tests section with the two commands of Task 1, step 6 and `tests/converge.sh`.
- [x] **Step 2: Check it.** Every variable in `defaults/main.yml` is in the README and the other way
  round.
- [x] **Step 3: Commit** as `Document supported versions and the bitlbee variable`.

### Finish

**Depends on:** Tasks 1 to 3

- [x] Set the spec's `**Status:**` to `Implemented` with the PR reference, in the last commit.
- [ ] After the PR is open: the workflow is green on it, which is the spec's done-when item 3.
