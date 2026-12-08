# F. System Operations

## 1. Boot Sequence & Display Handover

```mermaid
flowchart LR
    GRUB["GRUB (quiet, os_bootgfx=1)"] --> Initramfs["initramfs init-top: os-boot-renderer"]
    Initramfs -->|"DRM Master on /dev/dri/card0"| Systemd["systemd graphical.target -> os-session.service"]
    Systemd -->|"ExecStartPre stops os-boot-renderer / Plymouth"| Sup["os-shell Supervisor (root)"]
    Sup --> Greeter["os-shell --greeter (BootScreen -> LoginScreen)"]
    Greeter -->|"Auth OK, Greeter exits"| Desktop["os-shell --desktop (non-root user)"]
```

- **Initramfs Integration**: `initramfs/hooks/os-boot-renderer` copies `/usr/local/bin/os-boot-renderer` and `/etc/os/os.conf` into the initramfs and loads `vmwgfx`. `initramfs/scripts/init-top/os-boot-renderer` launches it early if `os_bootgfx=1` is in `/proc/cmdline`.
- **Fallback**: `scripts/disable-boot-renderer.sh` reverts to Plymouth (`os-minimal`).

---

## 2. Session, Login, Lock, and Power Lifecycle

- **Login**: `UserAccounts` lists local login-capable users (`/etc/passwd`, `uid >= 1000`). On login, `os-shell` writes `/etc/os/last-user` and spawns `--desktop --user <name> --auth-fd <fd>`.
- **Lock / Unlock**: `LockScreen.qml` overlays `DesktopScreen.qml` without exiting `--desktop`. Unlock authenticates via `--auth-fd` against the root supervisor's `PamAuthenticator`.
- **Logout**: Exiting `--desktop` returns control to the supervisor, which closes the PAM session, restores device ownership, and restarts `--greeter`.
- **Power Actions**: `ShellController::executePowerAction()` supports `reboot`, `poweroff`, and `suspend` via `systemctl` (or `sudo -n systemctl` authorized by `/etc/sudoers.d/os-power`).

---

## 3. System Updates & Automatic Reboot (`os-apply-update`)

1. `UpdateChecker` checks GitHub `main` (HTTPS API with `git ls-remote` fallback).
2. `os-apply-update` (`scripts/apply-update.sh`) logs to `/var/log/os-update.log` under `/run/os-update.lock` in a strict 10-step sequence:
   - Checks dependencies (`cmake`, `git`, `c++`, `ctest`) and free disk space (`>= 256 MB`).
   - Downloads `origin/main` into `/var/cache/os-update/os-2` (`-c safe.directory`).
   - Verifies commit SHA (`OS_UPDATE_EXPECTED_COMMIT`), `git fsck`, and required source files.
   - Configures and builds in `/var/cache/os-update/os-2/build` (auto-cleaning stale build caches).
   - Runs all `ctest --output-on-failure` tests and verifies built ELF binaries before touching the running OS.
   - Snapshots current OS files to `/var/cache/os-update/backup` and installs with `ERR`-trap rollback protection.
   - Verifies installed binaries, `os-session.service`, PAM config, sudoers, and initramfs.
   - Detects whether reboot is required (`/run/reboot-required` or changes to `src/`, `qml/`, `systemd/`, `initramfs/`, `plymouth/`, `config/`, `CMakeLists.txt`, or update/install scripts).
3. If reboot is required, writes `/var/lib/os-update/pending-verification` and emits `[REBOOT_REQUIRED:1]`. `UpdateChecker` displays `"Restart required"` → `"Restarting..."` and initiates `systemctl reboot`.
4. After reboot (`Boot Renderer → Login → Desktop`), `UpdateChecker::verifyPendingUpdateOnBoot()` verifies `OS_BUILD_COMMIT` matches `TARGET_COMMIT`, clears `pending-verification`, writes `last-completed`, and notifies the user.

---

## 4. Recovery Procedures

- **SSH Recovery**: Connect via SSH (`ssh -p 2222 <user>@127.0.0.1`) and run:
  ```bash
  sudo ~/os-2/scripts/uninstall.sh
  ```
- **VT2 Recovery**: Press `Ctrl+Alt+F2` (or VirtualBox `Host+F2`), log in on TTY2, and run `sudo ~/os-2/scripts/uninstall.sh`.
- **GRUB Override**: Press `e` at GRUB, append `systemd.unit=multi-user.target` to the `linux` line, press `Ctrl+X`, and run `uninstall.sh` or `disable-boot-renderer.sh`.
- **Update Rollback**: Automatic on install failure during `os-apply-update`; check `/var/log/os-update.log` for details.

## 5. Camera Permissions, Privacy Shutter & Biometric Troubleshooting

- **Camera Permissions**: `os-shell --desktop` opens `/dev/video0`..`/dev/video7` as the logged-in user; ensure the user belongs to the `video` group (`sudo usermod -aG video <user>`) if `/dev/video*` returns `Permission denied`.
- **Physical Privacy Shutter**: If the shutter is closed or frames are completely dark, Face Unlock stops scanning immediately, displays `"Camera is unavailable. Please turn ON your physical camera privacy shutter and try again."`, and offers **Retry** and **Use Password**.
- **Enrollment Removal & Recovery**: Enrolled templates can be removed from **Settings → Security & Privacy → Remove Face Data**, or via SSH/VT2 by deleting `~/.local/share/os-biometrics/<user>.tmpl`. Password authentication via Linux PAM always remains available as fallback.
