# ADR-0004: In-Session Lock Screen Overlay with `--auth-fd` Supervisor PAM IPC

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `qml/desktop/LockScreen.qml`, `qml/desktop/DesktopScreen.qml`, `qml/desktop/Island.qml`, `src/shell/main.cpp`, `src/shell/ShellController.cpp`

## Context & Problem
Locking the OS must secure the desktop with real PAM authentication without closing open desktop windows, losing Dynamic Island state, or causing DRM/KMS mode-set flicker.

## Considered Alternatives
1. Terminate `--desktop` and return to `--greeter` on lock.
2. Render `LockScreen.qml` inside `DesktopScreen.qml` (`z: 990`) and verify unlock passwords over a dedicated `AF_UNIX` `--auth-fd` socket to the root supervisor.

## Decision
Host `LockScreen.qml` and `Island.qml` (`z: 995`) inside `DesktopScreen.qml` and verify unlock passwords via `--auth-fd` (`deskSv`) through the root supervisor's `PamAuthenticator`.

## Consequences
- **Positive**: Zero DRM/KMS flicker, preserved window/notification state, continuous Dynamic Island, and no `/etc/shadow` access needed in the non-root desktop process.
- **Negative**: Unlock relies on the supervisor's `--auth-fd` IPC channel remaining open for the lifetime of `--desktop`.
