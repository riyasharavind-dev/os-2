# Architecture — Milestone 1

## Design Principles

1. **Single Executable, Privilege-Separated Lifecycle (`os-shell`)**:
   - `os-session.service` starts `os-shell` as `root` on VT1 (`/dev/tty1`).
   - **Supervisor** (`root`): Manages PAM session lifecycle and device ownership without initializing Qt.
   - **Greeter (`--greeter`)**: Displays Boot Screen → Login Screen on DRM/KMS (`eglfs_kms`) and sends credentials over an anonymous `AF_UNIX` `socketpair` to the supervisor. On authentication success, the greeter exits cleanly so DRM Master is released.
   - **Desktop (`--desktop --user <name>`)**: Supervisor transfers ownership of `/dev/dri/card0`, `/dev/tty1`, and `/dev/input/event*` to the authenticated user, drops all privileges (`initgroups`, `setgid`, `setuid`), sets `HOME`, `USER`, `XDG_RUNTIME_DIR`, and launches `--desktop` **as the non-root Linux user** displaying only the wallpaper.
2. **No Prebuilt Desktop or Compositor**: Targets Qt Quick directly on `eglfs` (`eglfs_kms`) over Linux DRM/KMS, Mesa EGL/GBM, and `libinput`—without X11, Wayland, Weston, GNOME, KDE, or XFCE.
3. **Configurable Identity & Assets**: Branding (`os_name`, `logo_path`) and desktop (`wallpaper_path`) are read from `/etc/os/os.conf` and `/etc/os/desktop.conf` (or `OS_CONF_PATH` / `OS_DESKTOP_CONF_PATH` overrides).

## Module Responsibilities

| Module | Public Header(s) | Responsibility |
| --- | --- | --- |
| `os_common` | `include/os/common/Config.hpp`, `Logger.hpp` | Config parsing and stderr logging |
| `os_display` | `include/os/display/DisplayManager.hpp` | `libdrm` probing, TTY/DRM/input ownership transfer & restore, Qt QPA env setup |
| `os_auth` | `include/os/auth/PamAuthenticator.hpp` | PAM authentication & RAII session handle |
| `os_session` | `include/os/session/SessionManager.hpp` | User lookup, `/run/user/<uid>`, PAM session lifecycle, child privilege drop |
| `os_wallpaper` | `include/os/wallpaper/WallpaperManager.hpp` | Wallpaper file resolution & QML URL |
| `os_bootgfx_core` | `include/os/bootgfx/BootGraphicsTypes.hpp`, `BootRenderer.hpp` | OS-independent pure-black + white bar boot renderer & animation |
| `os_bootgfx_drm` | `include/os/bootgfx/DrmDisplayBackend.hpp` | Linux DRM/KMS dumb-buffer display backend for `os-boot-renderer` |
| `os-boot-renderer` | `src/bootgfx/main.cpp` | Early-boot pure C++ loading renderer with clean DRM handover |
| `os-display-probe` | `src/probe/main.cpp` | Phase 0 VirtualBox DRM/KMS & input check |
| `os-shell` | `src/shell/ShellController.hpp`, `main.cpp` | Supervisor + `--greeter` + non-root `--desktop` host |
