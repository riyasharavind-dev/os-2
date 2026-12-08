# ADR-0002: Direct Qt6 `eglfs_kms` on Linux DRM/KMS Without X11 or Wayland

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `os_display`, `config/os.conf`, `src/probe/`

## Context & Problem
Project OS aims to own the entire graphical presentation from boot to desktop on minimal Linux (Ubuntu Server) without inheriting X11 or third-party desktop compositor overhead.

## Considered Alternatives
1. X11 + custom window manager.
2. Wayland compositor (e.g., Qt Wayland Compositor / wlroots).
3. Direct Qt 6 Quick on `eglfs` (`eglfs_kms`) over Linux DRM/KMS and `libinput`.

## Decision
Target Qt 6 `eglfs_kms` directly on `/dev/dri/card0` and `/dev/tty1`.

## Consequences
- **Positive**: Minimal dependencies, fast startup, full control over Boot → Login → Desktop rendering.
- **Negative**: External third-party X11/Wayland GUI apps are not composited inside `os-shell` (only single-process DRM Master ownership is active at a time).
