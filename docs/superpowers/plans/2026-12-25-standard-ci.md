# Standard CI for the irssi role

> **For agentic workers:** the line's own session does these tasks in order (superpowers:executing-plans);
> they are small and build on each other. Steps use checkboxes for tracking.

**Goal:** the irssi role runs the standard CI, loses no check, and is ready to publish from a tag.

**Architecture:** `ci.yml` calls only `tests/lint.sh` and `tests/run.sh <image>`. `run.sh` starts the
container on the host, and `cases.sh` holds what runs inside it.

**Tech stack:** GitHub Actions, bash, Docker, ansible-core 2.21.7, ansible-lint 26.11.1.

**Spec:** [One standard CI and Galaxy release for the 26 roles](https://github.com/michaelrigart/ansible-role-aliases/blob/feat/standard-ci/docs/superpowers/specs/2026-12-25-standard-ci-design.md),
step 6, signed in `609a894b6ab9e0be755699931f11b58093425dab` of `michaelrigart/ansible-role-aliases`

**Status:** In progress

## What is special here

- The test steps live in the workflow today: each job runs inside the image and calls
  `tests/converge.sh`. They move to `tests/run.sh` and `tests/cases.sh`; `tests/converge.sh` and
  `tests/strict.sh` go away.
- Both playbooks run in one container, defaults first, so that `tests/full.yml` adds to an installed
  irssi, as today. It needs the user `tester`.
- `namespace: michaelrigart` is already in `meta/main.yml`. Only the README's example changes.
- `tests/requirements.txt` is new. The tests use only `ansible.builtin`, so `ansible` is not in it.

## Global constraints

- `.github/workflows/ci.yml`, `tests/lint.sh`, `.ansible-lint` and `tests/requirements.txt` equal those of
  `origin/feat/standard-ci` of aliases (or its `main` once merged), byte for byte.
- `tasks`, `handlers`, `templates`, `defaults`, `files` and `vars` do not change. A fault in the role is
  parked, not fixed.
- Images `ubuntu:24.04` and `debian:13`. No dependency beyond the spec's.
- Nothing here pushes a tag.

## Review focus

1. A check that fails inside the container: `run.sh` exits non-zero on the host (Task 2).
2. A second run that changes something, in either playbook: it fails (Task 2).
3. A deprecation warning in a run that succeeds: it fails (Task 2).
4. The mounted checkout: the tests write nothing to it (Task 2, read-only mount).

## Task 1: The shared files

**Depends on:** nothing

**Files:** replace `.ansible-lint`; create `tests/lint.sh`, `tests/requirements.txt`

- [ ] **Step 1:** Copy the three files from aliases, with the mode `100755` for `lint.sh`.
- [ ] **Step 2:** `tests/lint.sh` exits 0 with both playbooks in its output and
  `Profile 'production' was required, and it passed`. With an unknown play key in `tests/full.yml` it
  exits non-zero; restore it.
- [ ] **Step 3:** Commit: `Lint with the shared settings`

## Task 2: One entry point for the tests

**Depends on:** Task 1 (`tests/requirements.txt`)

**Files:** create `tests/run.sh`, `tests/cases.sh`; delete `tests/converge.sh`, `tests/strict.sh`

**Interfaces:** `tests/run.sh <image>` runs on the host and exits 0 only when every check passes in a fresh
container of that image. Without an image it prints `usage: tests/run.sh <image>` and fails.

- [ ] **Step 1:** Write `tests/run.sh` as in aliases, and name the container `ansible-role-irssi-$$`.
- [ ] **Step 2:** Write `tests/cases.sh`. It installs `python3-apt` and `python3-venv`, then `ansible-core`
  at the version of `tests/requirements.txt` in `/tmp/venv`, and creates the user `tester`. For
  `tests/test.yml` and then `tests/full.yml` it runs the playbook twice and fails unless both runs pass
  and the second has `changed=0`. It fails when any of the four runs printed `[DEPRECATION WARNING]`.
  It ends with `PASS`.
- [ ] **Step 3:** `tests/run.sh` for `ubuntu:24.04` and for `debian:13`: `PASS`, exit 0, and `git status`
  shows nothing new.
- [ ] **Step 4:** Break one thing at a time and restore it; `tests/run.sh debian:13` exits non-zero each
  time:
  - in `tests/full.yml`, expect mode `0600` for `/home/tester/.irssi/config`;
  - in `tests/full.yml`, a `post_tasks` command with `changed_when: true`: the message names the second
    run of `tests/full.yml`;
  - in `tests/test.yml`, a `post_tasks` debug that prints `[DEPRECATION WARNING]`: the message names the
    warning.
- [ ] **Step 5:** Commit: `Start the role's tests from the host`

## Task 3: The workflow and the README

**Depends on:** Tasks 1 and 2 (it calls both scripts)

**Files:** replace `.github/workflows/ci.yml`; modify `README.md`

- [ ] **Step 1:** Copy `ci.yml` from aliases. `git hash-object` gives the same id for it and the files of
  Task 1 in both repositories.
- [ ] **Step 2:** README: the example uses `michaelrigart.irssi`, and Tests names
  `pip install -r tests/requirements.txt`, `tests/lint.sh` and `tests/run.sh debian:13`, which needs
  Docker. `MichaelRigart.` appears nowhere in `README.md`, `meta` or `tests`.
- [ ] **Step 3:** Galaxy's importer 0.4.45, in scratch, loads the role: name `irssi`, namespace
  `michaelrigart`, no error.
- [ ] **Step 4:** `tests/lint.sh` passes.
- [ ] **Step 5:** Commit: `Run the standard CI and publish from a version tag`
- [ ] **Step 6:** Right before the final review, fetch aliases and compare the four copied files again. If
  one differs: copy it, repeat `tests/lint.sh` and `tests/run.sh` for both images, and commit.

## Task 4: On GitHub

**Depends on:** Tasks 1 to 3, the final review and Codex's approval

- [ ] **Step 1:** Push the reviewed head and open the PR with the table below, on hold until aliases
  `v1.0.0` is published and the shared files still match. `lint`, both `role` jobs and `ci` are green;
  `publish` is skipped.
- [ ] **Step 2:** When the hold's wait ends, compare the four files with `main` of aliases. If one differs:
  Task 3 Step 6, a new review of the whole branch, and only then a push. The hold stays until then.

## Old and new

| Today | Where it runs now |
|---|---|
| Syntax check of `tests/test.yml` and `tests/full.yml` | `tests/lint.sh`, every playbook in `tests/` |
| `ansible-lint`, profile `production`, offline | the same, plus `strict`: a warning fails too |
| No deprecation warning in either | the same |
| `ubuntu:24.04` and `debian:13` | the same images, started by `tests/run.sh` |
| `tests/test.yml` twice, the second without a change | `tests/cases.sh` |
| `tests/full.yml` twice, the second without a change | `tests/cases.sh` |
| No deprecation warning in the four runs | `tests/cases.sh` |
| The checks in both playbooks | unchanged |
| ansible-core 2.21.3 | 2.21.7, from `tests/requirements.txt` |
| On pull requests | the same, and on pushes to `main` and version tags |
