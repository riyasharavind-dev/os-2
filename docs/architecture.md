# Architecture — Milestone 1

## Design Principles

1. **Single DRM Master (`os-shell`)**: Linux allows only one process to hold DRM Master on `/dev/dri/card0` at a time. Hosting Boot → Login → Desktop inside `os-shell` avoids VT-switch flicker and DRM handoff races while keeping all core logic in independent C++ libraries.
2. **No Prebuilt Desktop or Compositor**: Targets Qt Quick directly on `eglfs` (`eglfs_kms`) over Linux DRM/KMS, Mesa EGL/GBM, and `libinput`—without X11, Wayland, Weston, GNOME, KDE, or XFCE.
3. **Configurable Identity & Assets**: Branding (`os_name`, `logo_path`) and desktop (`wallpaper_path`) are read from `/etc/os/os.conf` and `/etc/os/desktop.conf` (or `OS_CONF_PATH` / `OS_DESKTOP_CONF_PATH` overrides).

## Module Responsibilities

| Module | Public Header(s) | Responsibility |
| --- | --- | --- |
| `os_common` | `include/os/common/Config.hpp`, `Logger.hpp` | Config parsing and stderr logging |
| `os_display` | `include/os/display/DisplayManager.hpp` | `libdrm` probing, TTY checks, Qt QPA env setup |
| `os_auth` | `include/os/auth/PamAuthenticator.hpp` | PAM authentication & RAII session handle |
| `os_session` | `include/os/session/SessionManager.hpp` | User lookup, `/run/user/<uid>`, session lifecycle |
| `os_wallpaper` | `include/os/wallpaper/WallpaperManager.hpp` | Wallpaper file resolution & QML URL |
| `os-display-probe` | `src/probe/main.cpp` | Phase 0 VirtualBox DRM/KMS & input check |
| `os-shell` | `src/shell/ShellController.hpp` | QML state machine (`boot` → `login` → `desktop`) |
