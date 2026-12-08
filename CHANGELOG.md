# Changelog

All notable changes to **Project OS (`os-2`)** are documented in this file.

## [Unreleased]

### Added
- **Engineering Documentation System**: Structured documentation under [docs/README.md](docs/README.md), including Architecture Decision Records ([docs/adr/README.md](docs/adr/README.md)), Technical Reference, Security, Testing, Operations, Release Notes, and End-User Guide.
- **Reliable OTA Update & Automatic Reboot Flow** (`1d3a3e0`):
  - Pre-install verification, `ctest` validation, ELF checks, `/var/cache/os-update/backup` rollback protection, and `/var/log/os-update.log` logging in `os-apply-update`.
  - Reboot requirement detection (`[REBOOT_REQUIRED:0|1]`), controlled `systemctl reboot` via `UpdateChecker`, and post-boot `OS_BUILD_COMMIT` verification against `/var/lib/os-update/pending-verification`.
  - `update_checker_test` CTest unit test suite (`src/shell/tests/test_update_checker.cpp`).
- **Upgraded Login & Lock Screen Experience** (`83073db`, updated):
  - Automatic local user account discovery (`UserAccounts`), password-only login/unlock, and Switch User support.
  - Both boot `LoginScreen.qml` and in-session `LockScreen.qml` now share Lock Screen wallpaper (`LockScreenSettings` with last-user config loading for the greeter), large digital clock/date, continuous `#000000` Dynamic Island with privacy masking, bottom-left Notification drawer, Power menu (Sleep, Restart, Shut Down), and **Settings → Lock Screen**.
- **Top & Bottom Control Bars, Full-Screen Launcher & Universal Search**:
  - Split system controls into Top Control Bar (`ControlBar.qml`) and Launcher + running applications into Bottom Control Bar (`BottomControlBar.qml`).
  - Full-screen `.desktop`-driven Launcher (`AppMenu.qml`, `AppRegistry`) with fixed top-left Universal Search (`SearchBar.qml`, `SearchService`).

### Changed
- Removed premature `systemctl restart os-session.service` from inside `scripts/apply-update.sh` so updates finish cleanly before rebooting.
- Updated root [README.md](README.md) and [docs/architecture.md](docs/architecture.md) to reflect the current architecture.

## [0.1.0] - Initial Milestone Foundation
- Privilege-separated `os-shell` (root supervisor + `--greeter` + non-root `--desktop`) on Qt 6 `eglfs_kms`.
- Early-boot `os-boot-renderer` (`libdrm` dumb buffers) and `os-minimal` Plymouth fallback.
- Core libraries (`os_common`, `os_display`, `os_auth`, `os_session`, `os_wallpaper`) and `os-display-probe`.
