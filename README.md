Ansible irssi Role
==================

An ansible role for installing and configuring irssi

Requirements
------------

- Ubuntu 24.04 or Debian 13
- ansible-core 2.21 or newer

Role Variables
--------------

```yaml
irssi_packages: list of packages and plugins that you want to install
irssi_config_directories: nested dictionary list with all directories needed to put configuration files. Also holds path, permissions, etc
  - owner: michael
    group: michael
    base_path: /home/michael
    directories:
      - name: .irssi
        mode: '0700'
      - name: .irssi/otr
        mode: '0700'
      - name: .irssi/scripts
        mode: '0755'
      - name: .irssi/scripts/autorun
        mode: '0755'
irssi_config_files: nested dictionary list with all configuration files. Also holds path, permissions, etc
  - owner: michael
    group: michael
    base_path: /home/michael/.irssi
    files:
      - name: default.theme
        mode: '0640'
      - name: config
        mode: '0640'
      - name: screen
        mode: '0700'
      - name: otr/otr.fp
        mode: '0600'
      - name: otr/otr.key
        mode: '0600'
      - name: scripts/screen_away.pl
        mode: '0664'
      - name: scripts/fnotify.pl
        mode: '0644'
irssi_autorun_files: dictionary
  - base_path: /home/michael/.irssi/scripts
    files:
      - screen_away.pl
      - fnotify.pl
irssi_bitlbee_config: file to install as /etc/bitlbee/bitlbee.conf. Empty (the default) skips it
```

The role does not install bitlbee by itself. To configure it, add the package too:

```yaml
irssi_packages:
  - irssi
  - irssi-scripts
  - bitlbee
irssi_bitlbee_config: bitlbee.conf
```

Example Playbook
-------------------------

```yaml
    - hosts: servers
      roles:
         - { role: MichaelRigart.irssi, become: true }
```

Upgrading
---------

- `bitlbee.conf` is only installed when `irssi_bitlbee_config` names a file. Before, the role always
  tried to install it, and failed.
- Only Ubuntu 24.04, Debian 13 and ansible-core 2.21 or newer are supported.

Tests
-----

```sh
tests/strict.sh ansible-playbook -i tests/inventory --syntax-check tests/test.yml tests/full.yml
tests/strict.sh ansible-lint
```

`tests/converge.sh` runs a playbook twice and fails when the second run changes something. It installs
packages on the machine it runs on, so use a throwaway container, as root. `tests/full.yml` needs a
user named `tester`.

```sh
tests/converge.sh tests/test.yml
tests/converge.sh tests/full.yml
```

License
-------

GPLv3

Author Information
------------------

Michaël Rigart <michael@netronix.be>
