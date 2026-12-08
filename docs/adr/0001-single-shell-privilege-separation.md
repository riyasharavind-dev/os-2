# ADR-0001: Single Graphical Shell with Root Supervisor and Non-Root Desktop

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `src/shell/main.cpp`, `os_session`, `os_auth`, `os_display`, `systemd/os-session.service.in`

## Context & Problem
Launching a custom Linux desktop on DRM/KMS requires privileged operations (PAM authentication, `/dev/dri/card0` and `/dev/tty1` ownership, `/run/user/<uid>` setup), but running the Qt Quick UI and user applications as `root` violates basic OS security boundaries.

## Considered Alternatives
1. Run the entire Qt shell as `root`.
2. Use a separate external display manager (e.g., LightDM/SDDM) plus a separate desktop binary.
3. Use a single `os-shell` binary with a privilege-separated root supervisor (no Qt) spawning `--greeter` and non-root `--desktop` children.

## Decision
Use a single `os-shell` executable with a non-Qt `root` supervisor that spawns `--greeter`, authenticates via `AF_UNIX` socketpair + PAM, transfers DRM/TTY/input device ownership, drops privileges, and runs `--desktop --user <name>` as the authenticated non-root user.

## Consequences
- **Positive**: Desktop UI and apps run unprivileged; single binary deployment; clean PAM session lifecycle.
- **Negative**: Requires careful DRM Master release between `--greeter` exit and `--desktop` startup.
