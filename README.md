# OS — Desktop Environment v0.1 (Milestone 1)

Minimal graphical boot-to-login-to-wallpaper-desktop environment built in **C++20**, **Qt 6 Quick / QML**, and **CMake** on a Linux kernel foundation.

## Milestone 1 Scope

**Power ON → Boot Screen → Login Screen (PAM) → Wallpaper-Only Desktop**

- **Boot Screen**: Dark screen, configurable OS logo/name, minimal loading indicator.
- **Login Screen**: Full-screen centered login UI, avatar placeholder, username & password fields, password visibility toggle, PAM authentication against real Linux accounts, inline error feedback.
- **Desktop**: Full-screen aspect-fitted configurable wallpaper only (no taskbar, dock, menu bar, icons, widgets, or notifications).

## Architecture

- **Executables**:
  - `os-display-probe`: Minimal DRM/KMS + Qt EGLFS + `libinput` verification tool.
  - `os-shell`: Single display-owning graphical host transitioning cleanly across Boot → Login → Desktop.
- **Modular Libraries**:
  - `os_common`: `key=value` configuration parser and structured logger.
  - `os_display`: DRM/KMS device probing (`libdrm`), TTY checks, Qt QPA setup.
  - `os_auth`: PAM authentication (`libpam`), zero plaintext password storage.
  - `os_session`: Linux user lookup (`getpwnam_r`), `/run/user/<uid>` setup, PAM session lifecycle.
  - `os_wallpaper`: Configurable wallpaper path and display settings.

## Quick Start (Ubuntu Server 24.04.5 LTS VM)

See [docs/build-and-test.md](docs/build-and-test.md) for full dependency installation, `os-display-probe` verification, and `os-shell` testing instructions, and [docs/architecture.md](docs/architecture.md) for module details.
