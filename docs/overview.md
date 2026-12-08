# A. Project Overview

## 1. Introduction and Vision

**Project OS** (`os-2`, current project version `0.1.0` in [CMakeLists.txt](../CMakeLists.txt)) is a custom Linux-based graphical operating system environment that owns the full user experience from early kernel boot through login, desktop interaction, system settings, and over-the-air updates.

Instead of layering on top of X11, Wayland, or a prebuilt desktop environment (GNOME, KDE, XFCE), Project OS runs a single privilege-separated graphical host (`os-shell`) directly on **Linux DRM/KMS** via **Qt 6 Quick (`eglfs_kms`)**, paired with an independent C++ early-boot renderer (`os-boot-renderer`).

---

## 2. Goals and Non-Goals

### Goals
- **Cohesive Boot-to-Desktop Ownership**: Seamless visual and DRM/KMS ownership transition from early boot (`os-boot-renderer` or `os-minimal` Plymouth fallback) → Login → Desktop → Lock Screen.
- **Privilege Separation**: Run display rendering and desktop apps as an authenticated non-root Linux user while isolating PAM authentication and device ownership handover in a root supervisor.
- **Native System Integration**: Use real Linux accounts (`/etc/passwd`, Linux PAM), `.desktop` application discovery, `systemd` (`os-session.service`), and `lsblk`/udev storage monitoring.
- **Safe Self-Updating**: Support in-OS updates (`os-apply-update`) with pre-install verification, backup/rollback on install failure, controlled reboot, and post-boot commit verification.

### Non-Goals
- Running an X11 or Wayland multi-client compositor (external X11/Wayland apps are not composited inside `os-shell` today).
- Supporting Windows or macOS as runtime OS targets (Windows is used only for source editing/Git; builds and runtime execute on Linux).
- Replacing the Linux kernel or Debian/Ubuntu userland package manager.

---

## 3. Current Development Status & Capabilities

| Capability | Status | Implementation Notes |
| --- | --- | --- |
| Early-boot DRM/KMS renderer (`os-boot-renderer`) | **Implemented** | Pure C++20 + `libdrm` dumb buffers; initramfs hook & `init-top` script |
| Plymouth fallback boot splash (`os-minimal`) | **Implemented** | Configured by `scripts/setup-boot-splash.sh` |
| Privilege-separated `os-shell` supervisor/greeter/desktop | **Implemented** | Root supervisor + `--greeter` + non-root `--desktop --user <name>` |
| Automatic local user discovery & PAM login | **Implemented** (`Needs Verification` on latest build) | `UserAccounts` scans `/etc/passwd` (`uid >= 1000`); password-only login + Switch User |
| In-session Lock Screen & Settings → Lock Screen | **Implemented** (`Needs Verification` on latest build) | `LockScreen.qml`, `LockScreenSettings`, `--auth-fd` PAM IPC |
| Desktop, Top/Bottom Control Bars, Full-screen App Launcher | **Implemented** | `DesktopScreen.qml`, `ControlBar.qml`, `BottomControlBar.qml`, `AppMenu.qml`, `AppRegistry` |
| Universal Search (Apps) | **Implemented** | `SearchService` + `SearchBar.qml`; Files/Settings search providers are `Planned` |
| Dynamic Island & Notification Center | **Implemented** | `Island.qml` + `NotificationCenter.qml` + `NotificationManager` |
| Built-in Files & Settings apps | **Implemented** | `FilesWindow.qml` (`FilesController`, `StorageMonitor`) and `SettingsWindow.qml` |
| Reliable OTA Update, Rollback & Auto-Reboot | **Implemented** (`Needs Verification` on latest build) | `UpdateChecker` + `os-apply-update` + post-boot commit check |
| Automated CTest unit tests (`bootgfx_core_test`, `update_checker_test`) | **Implemented** (`Needs Verification` on Linux VM) | Executed on Linux build host |
| Signed binary OS package delivery | **Planned** | Updates currently build from verified GitHub `main` source |

---

## 4. Supported Platforms and Hardware

- **Target OS**: Ubuntu Server 24.04.5 LTS (x86_64) or compatible Linux distribution with `systemd`, `libdrm`, `libpam`, `libinput`, Mesa EGL/GBM, and Qt 6.
- **Tested Virtualization Environment**: Oracle VirtualBox (`vmwgfx` DRM/KMS driver, `/dev/dri/card0`, `/dev/tty1`).
- **Development Host**: Any editor environment (e.g., Windows host editing `D:\os-dev` synced via GitHub `main` to the Linux VM).

---

## 5. Technology Stack

| Layer | Technology |
| --- | --- |
| Language | C++20, QML / JavaScript (Qt Quick), POSIX Shell / Bash |
| UI & Platform | Qt 6 (`Core`, `Gui`, `Qml`, `Quick`, `Network`) on `eglfs` (`eglfs_kms`) |
| Graphics / Input | Linux DRM/KMS (`libdrm`), Mesa EGL/GBM, `libinput` |
| Authentication & Session | Linux PAM (`libpam`), `systemd` (`os-session.service`) |
| Build & Test | CMake 3.22+, Ninja / Make, CTest |

---

## 6. Terminology & Glossary

| Term | Definition |
| --- | --- |
| **Supervisor** | Root `os-shell` parent process managing VT1, DRM/input ownership, PAM sessions, and child lifecycles. |
| **Greeter** | `os-shell --greeter` child process rendering the Boot Screen and Login Screen before user authentication. |
| **Desktop** | `os-shell --desktop --user <name>` child process running as the authenticated non-root Linux user. |
| **`os-session.service`** | The `systemd` unit that launches and supervises `os-shell` on `/dev/tty1`. |
| **DRM Master** | Exclusive kernel graphics-mode ownership on `/dev/dri/card0` required by `os-boot-renderer` and Qt `eglfs_kms`. |
| **Dynamic Island** | Persistent top-center `#000000` rounded-rectangle status pill shared across Desktop and Lock Screen. |
| **`os-apply-update`** | Installed root helper (`/usr/local/bin/os-apply-update`, from `scripts/apply-update.sh`) that downloads, verifies, builds, backs up, installs, and schedules verification for OS updates. |
