# B. System Architecture

## 1. High-Level Architecture

Project OS uses a **single graphical shell architecture** (`os-shell`) running directly on Linux DRM/KMS (`eglfs_kms`) without X11 or Wayland, paired with an independent early-boot renderer (`os-boot-renderer`).

```mermaid
flowchart TD
    Boot["Early Boot: os-boot-renderer (initramfs) or Plymouth os-minimal"] -->|"DRM Master Handover via os-session.service"| Sup["os-shell Supervisor (root, no Qt)"]
    Sup -->|"Fork + AF_UNIX auth socketpair"| Greeter["os-shell --greeter (Qt6 eglfs_kms)"]
    Greeter -->|"BootScreen -> LoginScreen (credentials via socket)"| Sup
    Sup -->|"PAM Auth + Session Open + Device chown"| Desktop["os-shell --desktop --user <name> (non-root Qt6 eglfs_kms)"]
    Desktop -->|"AF_UNIX unlock socketpair (--auth-fd)"| Sup
    Desktop -->|"sudo -n /usr/local/bin/os-apply-update"| Updater["os-apply-update (root)"]
```

---

## 2. Process and Service Architecture

- **`os-session.service`** ([os-session.service.in](../systemd/os-session.service.in)):
  - Runs `os-shell` as `root` on `TTYPath=/dev/tty1` (`Conflicts=getty@tty1.service plymouth-quit.service plymouth-quit-wait.service`).
  - `ExecStartPre` clears `/dev/tty1`, gracefully terminates `/run/os-boot-renderer.pid` if running, or runs `plymouth quit --retain-splash`.
- **Supervisor (`os-shell`, `root`)**:
  - Initializes `DisplayManager` and `SessionManager`, activates VT1, sets `KD_GRAPHICS` (`setVtGraphicsMode(true)`), and never initializes `QGuiApplication`.
  - Spawns `--greeter` with an `AF_UNIX` `SOCK_STREAM` socketpair (`sv[0]`/`sv[1]`).
  - Handles `AUTH <user>\t<pass>` over the socketpair via `SessionManager::beginSession()`.
  - On authentication success, waits for `--greeter` to exit (releasing DRM Master), transfers ownership of `/dev/dri/card0`, `/dev/tty1`, and `/dev/input/event*` to the authenticated user (`grantDisplayAccess`), creates a second `AF_UNIX` socketpair (`deskSv`) for Lock Screen unlock verification, drops privileges (`initgroups`, `setgid`, `setuid`), and runs `--desktop --user <name> --auth-fd <fd>`.
  - On desktop exit (logout), closes the PAM session and restores device ownership (`restoreDisplayAccess()`).

---

## 3. Display Ownership & Lifecycle

1. **Early Boot (`os-boot-renderer`)**: Acquires DRM Master on `/dev/dri/card0`, renders pure `#000000` with animated white progress bar using `libdrm` dumb buffers, and exits on `SIGTERM` from `os-session.service` `ExecStartPre`.
2. **Greeter (`os-shell --greeter`)**: Acquires DRM Master via Qt `eglfs_kms` to render `BootScreen` → `LoginScreen`. Exits cleanly before `--desktop` launches so DRM Master is released.
3. **Desktop (`os-shell --desktop`)**: Acquires DRM Master as the non-root user.
4. **In-Session Lock Screen**: Rendered inside `DesktopScreen.qml` (`z: 990`) so DRM Master is **never** dropped or reacquired on lock/unlock, eliminating flicker.

---

## 4. Inter-Module Communication & Data Flow

```mermaid
sequenceDiagram
    participant U as User
    participant G as os-shell --greeter
    participant S as os-shell Supervisor (root)
    participant D as os-shell --desktop (user)
    participant P as Linux PAM

    G->>S: AF_UNIX Auth IPC (username + password)
    S->>P: pam_authenticate + pam_acct_mgmt + pam_open_session
    P-->>S: Success
    S-->>G: OK
    G--xS: Exit (releases DRM Master)
    S->>D: chown DRM/TTY/input + drop privileges + spawn (--auth-fd)
    U->>D: Lock Screen -> Enter Password
    D->>S: AF_UNIX Unlock IPC (--auth-fd)
    S->>P: pam_authenticate (selected user)
    P-->>S: OK / Error
    S-->>D: OK / Error
```

---

## 5. Module Dependencies

| Module | Type | Depends On | Responsibility |
| --- | --- | --- | --- |
| `os_common` | Static lib | C++20 stdlib | `Config` (`key=value` parser) and `Logger` |
| `os_display` | Static lib | `os_common`, `libdrm` | DRM/KMS probing, VT/device ownership, Qt QPA env |
| `os_auth` | Static lib | `os_common`, `libpam` | `PamAuthenticator`, RAII `PamSessionHandle` |
| `os_session` | Static lib | `os_common`, `os_auth` | User lookup (`getpwnam_r`), `/run/user/<uid>`, privilege drop |
| `os_wallpaper` | Static lib | `os_common` | Wallpaper path resolution & QML URL formatting |
| `os_bootgfx_core` | Static lib | C++20 stdlib | Platform-independent boot progress rendering |
| `os_bootgfx_drm` | Static lib | `os_bootgfx_core`, `os_common`, `libdrm` | Linux DRM/KMS dumb-buffer backend |
| `os-boot-renderer` | Executable | `os_bootgfx_drm` | Early-boot splash process |
| `os-display-probe` | Executable | `os_common`, `os_display`, Qt6 | Standalone DRM/KMS & input diagnostic probe |
| `os-shell` | Executable | All libs + Qt6 (`Core`, `Gui`, `Qml`, `Quick`, `Network`) | Supervisor, Greeter, and Desktop shell |
