# ADR-0003: Independent Early-Boot C++ DRM Renderer (`os-boot-renderer`)

- **Status**: Accepted
- **Date**: 2026-12-08
- **Related Components**: `src/bootgfx/`, `initramfs/`, `systemd/os-session.service.in`, `plymouth/os-minimal/`

## Context & Problem
Relying solely on Plymouth or waiting until `graphical.target` starts `os-shell` can expose kernel console text or mode-set flickers during early boot.

## Considered Alternatives
1. Plymouth only.
2. Independent pure-C++ `libdrm` dumb-buffer renderer (`os-boot-renderer`) started in `initramfs` `init-top`, with Plymouth retained as a fallback.

## Decision
Implement `os-boot-renderer` in `src/bootgfx/` using `libdrm` dumb buffers and hand over cleanly to `os-shell` via `os-session.service` `ExecStartPre` + `KD_GRAPHICS`. Keep `os-minimal` Plymouth as fallback via `scripts/disable-boot-renderer.sh`.

## Consequences
- **Positive**: Deterministic pure-black + minimal progress bar from `initramfs` through `os-shell` startup.
- **Negative**: Requires `update-initramfs -u` whenever `os-boot-renderer` or initramfs scripts change.
