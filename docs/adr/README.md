# I. Architecture Decision Records (ADRs)

This directory records major architectural decisions for Project OS using a consistent ADR format (`Context`, `Problem`, `Considered Alternatives`, `Decision`, `Consequences`, `Related Components`).

| ID | Title | Status |
| --- | --- | --- |
| [ADR-0001](0001-single-shell-privilege-separation.md) | Single Graphical Shell with Root Supervisor and Non-Root Desktop | Accepted |
| [ADR-0002](0002-direct-eglfs-kms-without-compositor.md) | Direct Qt6 `eglfs_kms` on Linux DRM/KMS Without X11 or Wayland | Accepted |
| [ADR-0003](0003-early-boot-drm-renderer.md) | Independent Early-Boot C++ DRM Renderer (`os-boot-renderer`) | Accepted |
| [ADR-0004](0004-in-session-lock-screen-overlay.md) | In-Session Lock Screen Overlay with `--auth-fd` Supervisor PAM IPC | Accepted |
| [ADR-0005](0005-verified-ota-update-and-controlled-reboot.md) | Verified OTA Update with Pre-Install Backup and Controlled Post-Install Reboot | Accepted |
| [ADR-0006](0006-local-biometric-face-unlock-and-pam.md) | Local V4L2 Biometric Processing and Supervisor PAM Account Verification | Accepted |
