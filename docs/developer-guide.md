# E. Developer Guide

## 1. Development Environment & Workflow

- **Source Editing**: Edit source code in `D:\os-dev` (Windows) and sync to the Ubuntu Server 24.04.5 LTS VM (`ownos-dev`) via Git (`main` branch). Do not edit the VM directly over SSH.
- **Required Linux Packages**:
  - `cmake` (>= 3.22), `ninja-build`, `g++` (C++20), `pkg-config`, `git`
  - Qt 6 development packages (`qt6-base-dev`, `qt6-declarative-dev`, and optionally `qt6-webengine-dev` + `qml6-module-qtwebengine-quick` for full HTML5/JS Browser rendering)
  - `libdrm-dev`, `libpam0g-dev`, `libinput-dev`, Mesa EGL/GBM (`libgbm-dev`, `libegl-dev`)

---

## 2. Build, Test, and Install (Ubuntu VM)

```bash
cd ~/os-2
git pull origin main
./scripts/build.sh
ctest --test-dir build --output-on-failure
sudo ./scripts/install.sh
sudo systemctl restart os-session.service
```

> **Note**: Always `touch src/shell/shell.qrc src/probe/probe.qrc` (handled automatically by `scripts/build.sh`) when modifying QML files so CMake `AUTORCC` rebuilds embedded resources.

---

## 3. Debugging Procedures

- **Service & Shell Logs**:
  ```bash
  journalctl -u os-session.service -b --no-pager
  ```
- **Verify Running Process Privilege Separation**:
  ```bash
  ps -eo pid,ppid,user,uid,args | grep os-shell
  ```
  Expected: `os-shell` supervisor as `root`, and `os-shell --desktop --user <name>` as the non-root user.
- **Standalone DRM/Input Probe**:
  ```bash
  sudo systemctl stop os-session.service
  sudo /usr/local/bin/os-display-probe
  sudo systemctl start os-session.service
  ```
- **OTA Update Logs**:
  ```bash
  cat /var/log/os-update.log
  ```

---

## 4. Coding, Naming, and Organization Conventions

- **C++20**: Public library headers live under `include/os/<module>/`; implementations live under `src/<module>/`. `os-shell` application classes live in `src/shell/` (`os::shell` namespace).
- **Qt/QML**: QML modules are organized by lifecycle stage under `qml/` (`boot/`, `login/`, `desktop/`, `apps/`, `components/`, `probe/`) and compiled via `src/shell/shell.qrc`.
- **Naming**:
  - C++ classes: `PascalCase` (`UpdateChecker.hpp`, `UserAccounts.cpp`).
  - QML components: `PascalCase` (`LockScreen.qml`, `SettingsWindow.qml`).
  - Systemd service: `os-session.service` (do not reference a nonexistent `os-shell.service`).
- **Git Workflow**: Commit clean, scoped changes to `main`; never force-push.

---

## 5. Mandatory Documentation Maintenance Rule

Documentation maintenance is required for every meaningful change:
1. Inspect affected docs in `docs/` and `CHANGELOG.md`.
2. Update technical, architectural, operational, security, or testing docs to match the final implementation.
3. Update Mermaid diagrams if process or component relationships changed.
4. Keep status labels accurate (`Implemented`, `Partially Implemented`, `Planned`, `Deprecated`, `Not Implemented`, `Needs Verification`).
5. Verify relative links and commit documentation changes alongside code changes.
