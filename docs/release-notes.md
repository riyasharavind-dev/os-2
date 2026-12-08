# J. Release and Change Management

See [CHANGELOG.md](../CHANGELOG.md) for the complete chronological change log.

---

## Release Information (`v0.1.0` / `main`)

- **Project Version**: `0.1.0` (defined in [CMakeLists.txt](../CMakeLists.txt))
- **Target Platform**: Ubuntu Server 24.04.5 LTS (`x86_64`) with Qt 6, `libdrm`, `libpam`, and `systemd`.
- **Active Branch**: `main`

---

## Recent Release Highlights

### 1. Reliable OS Update & Automatic Reboot (`1d3a3e0`)
- **User-Visible Functionality**:
  - **Settings → System Update** now shows accurate stages: *Checking for updates*, *Downloading*, *Verifying*, *Installing*, *Restart required*, *Restarting*, and *Update completed*.
  - Updates that require a restart automatically reboot the OS after installation completes and notify **"OS Update Completed"** only after booting into the updated build.
  - Failed updates preserve the running OS, restore backups if installation was interrupted, and surface `/var/log/os-update.log`.
- **Technical Impact**:
  - `os-apply-update` no longer restarts `os-session.service` mid-script.
  - Added `/var/lib/os-update/pending-verification` and `update_checker_test` (`CTest`).
- **Verification Status**: `Needs Verification` on Ubuntu VM.

### 2. Lock Screen, User Discovery & Continuous Dynamic Island (`83073db`)
- **User-Visible Functionality**:
  - Automatic detection of local user accounts with password-only Login and Lock Screen unlock.
  - Customizable Lock Screen wallpaper, large digital clock, privacy-aware Dynamic Island & Notifications, and Power menu.
- **Technical Impact**:
  - Added `UserAccounts`, `LockScreenSettings`, `LockScreen.qml`, and `--auth-fd` PAM IPC for non-root unlock.
- **Verification Status**: `Needs Verification` on Ubuntu VM.

---

## Migration & Compatibility Notes

- **Service Unit Name**: Always use `os-session.service` (not `os-shell.service`).
- **Updating an Existing VM Installation**:
  ```bash
  cd ~/os-2 && git pull origin main
  ./scripts/build.sh
  sudo ./scripts/install.sh
  sudo systemctl restart os-session.service
  ```
