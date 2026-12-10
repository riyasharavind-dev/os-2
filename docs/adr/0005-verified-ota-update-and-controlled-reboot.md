# ADR-0005: Verified OTA Update with Pre-Install Backup and Post-Install Restart

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `scripts/apply-update.sh`, `src/shell/UpdateChecker.hpp`, `src/shell/UpdateChecker.cpp`, `qml/apps/SettingsWindow.qml`

## Context & Problem
Previously, `os-apply-update` ran `systemctl restart os-session.service` from inside `os-shell`'s cgroup, killing `os-shell` mid-update without rollback protection, reboot detection, or post-boot verification.

## Considered Alternatives
1. Continue restarting `os-session.service` inline from `apply-update.sh`.
2. Separate pre-install build/verification/backup from installation, detect restart requirements, let the user restart explicitly, and verify the active commit on the next boot.

## Decision
Implement pre-install verification + backup/rollback in `scripts/apply-update.sh`, report restart requirements without rebooting automatically, expose `UpdateChecker::triggerReboot()` only through the user's **Restart Now** action, and verify `OS_BUILD_COMMIT` against `/var/lib/os-update/pending-verification` after restart.

## Consequences
- **Positive**: Running OS is untouched if build/tests fail; failed installs restore previous binaries/configs; the user controls when to restart; `"Update completed"` is reported only after booting into the updated build.
- **Negative**: Runtime updates require a source build on the target host until signed binary packages are introduced.
