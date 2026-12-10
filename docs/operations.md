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

## 3. System Updates, CI Gate & Transactional Rollback (`os-apply-update`)

1. **Authoritative Build & CI Release Gate (`.github/workflows/ci.yml`, `scripts/verify-release.sh`)**:
   - Every push/PR to `main` runs `./scripts/verify-release.sh --clean` on Ubuntu 24.04 with Qt6 + `qt6-webengine-dev` + `qml6-module-qtwebengine`, verifying:
     - Required source, service (`os-session.service.in`), PAM (`os-login`), `.desktop`, Plymouth, and asset files.
     - Clean CMake `Release` configure & full compilation.
     - Complete `ctest --output-on-failure` execution (`QT_QPA_PLATFORM=offscreen`).
     - Staged `DESTDIR` installation (`cmake --install`) and `systemd` unit `ExecStart` validation.
     - Relative Markdown link integrity across `README.md`, `CHANGELOG.md`, and `docs/**/*.md`.
     - Simulated install-failure rollback verification of `scripts/apply-update.sh`.
   - `./scripts/build.sh` wraps `./scripts/verify-release.sh` so local development and CI use the exact same pipeline.
2. **Update Discovery & Transactional Execution**:
   - `UpdateChecker` checks the configured GitHub `main` branch (HTTPS API with `git ls-remote` fallback) and tracks `Checking`, `Downloading`, `Verifying`, `Building`, `Testing`, `Installing`, `RestartRequired`, `Restarting`, `Completed`, and `Failed`.
   - `os-apply-update` (`scripts/apply-update.sh`) runs under `/run/os-update.lock`, logs to `/var/log/os-update.log`, and executes:
     1. **Environment & Dependencies (`[STAGE:10]`)**: Verifies `cmake`, `git`, `c++`, `ctest`, disk space (`>= 256 MB`), and installs `qt6-webengine-dev` / `qml6-module-qtwebengine-quick` if missing.
     2. **Download (`[STAGE:20]`)**: Fetches `origin/main` into `/var/cache/os-update/os-2` without touching user data (`/home/*`).
     3. **Source & Commit Verification (`[STAGE:30]`)**: Verifies the expected commit SHA, `git fsck`, and required files. Settings passes the expected SHA as an explicit helper argument across the `sudo` privilege boundary.
     4. **Build (`[STAGE:45]`)**: Clears stale `Qt6WebEngineQuick` `NOTFOUND` caches, configures `Release`, and compiles all targets.
     5. **Test (`[STAGE:60]`)**: Runs `ctest --output-on-failure` and verifies built ELF binaries (`os-shell`, `os-boot-renderer`, `os-display-probe`). Never skips tests or ignores non-zero exit codes.
     6. **Backup (`[STAGE:70]`)**: Snapshots `/usr/local/bin/*`, `/etc/os/*`, `os-session.service`, `/etc/pam.d/os-login`, `/usr/share/os/assets/*`, `/usr/share/plymouth/themes/os-minimal/*`, and `/usr/share/applications/os-*.desktop` into `/var/cache/os-update/backup`.
     7. **Install (`[STAGE:80]`)**: Installs via `cmake --install` under an `ERR` trap that automatically restores the backup if any installation or post-install check fails.
     8. **Final Verification (`[STAGE:90]`)**: Validates installed ELF binaries, systemd unit (`systemd-analyze verify`), PAM config, sudoers (`visudo -cf`), and initramfs hooks, then commits `installed-commit`.
     9. **Restart Decision (`[STAGE:95]` / `[STAGE:100]`)**: Reports whether a restart is required when core binaries, QML, systemd, initramfs, Plymouth, config, or build scripts changed. Neither Settings nor the terminal updater restarts automatically; the user chooses **Restart Now** in Settings or explicitly runs `sudo systemctl reboot`.
   - If any stage fails, `UpdateChecker` surfaces the failing stage, error line, exit code, and `/var/log/os-update.log` path. It never reboots into a partially installed OS.
   - If automatic rollback itself fails, the updater logs a `CRITICAL` recovery error and identifies the snapshot and log path; Settings reports that manual recovery may be required instead of claiming the previous OS was preserved.
   - Settings displays installed/latest commit information, update status and progress, errors, recent update/rollback history (including target commit SHAs), and the explicit restart action. History is summarized from the same `/var/log/os-update.log` written by `os-apply-update`.
3. **Post-Boot Verification**:
   - After reboot (`Boot Renderer → Login → Desktop`), `UpdateChecker::verifyPendingUpdateOnBoot()` verifies `OS_BUILD_COMMIT` matches `TARGET_COMMIT`, clears `pending-verification`, writes `last-completed`, and notifies the user.

### Local Developer Update Command (`os-update`)

`os-update` is installed by CMake to `/usr/local/bin/os-update`. It runs as a regular user, checks the current source checkout, and delegates building, testing, snapshotting, deployment, verification, and rollback to the same `os-apply-update` service used by Settings.

1. Run `os-update` from inside the OS source Git working tree.
2. The command reads the repository URL and target branch from `os-apply-update`, requires the current branch to track that configured branch, and rejects tracked or untracked changes before fetching.
3. It fetches the configured remote, refuses local-only commits or divergence, and only fast-forwards the source checkout. It passes that exact SHA to `os-apply-update`; the service independently fetches/builds its managed source cache and rejects a different commit.
4. The shared updater configures and builds with CMake, runs all CTest tests, validates built binaries, snapshots installed files, deploys and verifies, and restores the previous installed snapshot if deployment fails.
5. If the build or tests fail before deployment, the installed OS remains untouched. The source checkout may already have fast-forwarded and is not reset automatically. The terminal prints the error and update log path. No restart is automatic; it prints an explicit restart instruction if required.

Install/activate the command on Ubuntu:

```bash
# From the clean source checkout, as the regular development user:
./scripts/build.sh
sudo ./scripts/install.sh

# From that checkout, as the regular user:
os-update
```

`scripts/install.sh` installs the command and configures the existing non-interactive sudo permission for the update helper. The local command stops clearly if that permission is unavailable. Review `git status`, then commit or move local work before retrying; the command never stashes, discards, resets, or merges divergent local commits.

### Release Checklist & Troubleshooting

- **Before Pushing to `main`**:
  1. Run `./scripts/verify-release.sh --clean` on Linux (or confirm GitHub Actions **Release Readiness CI** passes on the PR/commit).
  2. Verify no header/implementation mismatches, uninitialized pointers, or stale `CMakeCache.txt` entries remain.
- **Common Update Failures**:
  - *Build or CTest failure (`exit 8`)*: Running OS was untouched; inspect `/var/log/os-update.log` for the exact failing compiler line or `CHECK failed` assertion.
  - *Install failure (`[STAGE:80]`/`[STAGE:90]`)*: `rollback_on_error` automatically restores `/usr/local/bin/*`, `/etc/os/*`, systemd/PAM, assets, Plymouth, and `.desktop` entries.
  - *Dry-run / Rollback test*: Run `OS_UPDATE_ALLOW_NONROOT=1 OS_UPDATE_DRY_RUN=1 ./scripts/apply-update.sh` (with isolated `OS_UPDATE_*` paths) to validate without modifying the system.
  - *Local updater safety test*: Run `bash scripts/test-os-update.sh` to verify dirty source changes are rejected without changing their content or commit.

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
