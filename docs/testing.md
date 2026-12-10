# H. Testing and Quality Assurance

## 1. Testing Strategy

Project OS combines automated C++ unit tests (`CTest`) with structured manual verification on the target Linux VM (`ownos-dev`, Ubuntu Server 24.04.5 LTS, VirtualBox `vmwgfx`).

> **Accuracy Rule**: Only tests executed on the target Linux build environment after the latest commit are marked passed. Tests not yet executed on the latest commit are marked `Needs Verification`.

---

## 2. Automated Unit Tests (`CTest`)

| Test Target | Source | Coverage | Status |
| --- | --- | --- | --- |
| `bootgfx_core_test` | `src/bootgfx/tests/test_bootgfx_core.cpp` | `BootRenderer` core progress/buffer logic | `Needs Verification` on latest VM build |
| `update_checker_test` | `src/shell/tests/test_update_checker.cpp` | Stage/reboot parsing, failure-stage reporting, post-boot commit match/mismatch, reboot callback | `Needs Verification` (run `ctest` on VM / CI) |
| `biometric_auth_test` | `src/shell/tests/test_biometric_auth.cpp` | Enrollment, `0600` template, match/reject, liveness, shutter-closed, lockout, camera-unavailable | `Needs Verification` (run `ctest` on VM) |
| `files_controller_test` | `src/shell/tests/test_files_controller.cpp` | Navigation (Back/Forward/Up), Search/Sort, New Folder, Rename, Copy/Paste, Move, Trash/Restore, Properties | `Needs Verification` (run `ctest` on VM) |
| `battery_monitor_test` | `src/shell/tests/test_battery_monitor.cpp` | Charging/discharging/full/unavailable sysfs states and `chargingStarted`/`chargingStopped` edge triggers | `Needs Verification` (run `ctest` on VM) |
| `browser_and_index_test` | `src/shell/tests/test_browser_and_index.cpp` | `AddressResolver` (URL/IPv4/localhost/domain/path vs Google/DuckDuckGo/Bing search), single-physical-file categorization, `.part`/`.crdownload` exclusion, File Manager sync, `download.bin` guard, privacy/pause/history | `Needs Verification` (run `ctest` on CI / VM) |
| `control_center_test` | `src/shell/tests/test_control_center.cpp` | Sysfs backlight/ethernet/sensor probing, unsupported hardware feedback, DND/NotificationManager integration, Dark Mode & Quick Actions layout persistence | `Needs Verification` (run `ctest` on CI / VM) |
| `control_center_ui_test` | `src/shell/tests/test_control_center_ui.cpp` | Offscreen panel/module creation, dimensions, 12 grid slots, missing Wi-Fi adapter state, semantic Phosphor mapping, Theme invalid-mode fallback, and independent slider failure fallback | `Needs Verification` (run `ctest` on VM) |
| `control_bar_test` | `src/shell/tests/test_control_bar.cpp` | Loads the unified bar in an offscreen `QQuickWindow` scene, traverses Repeater delegates through `QQuickItem` visual children, and verifies the registered Phosphor fallback SVG reaches `Ready` | `Needs Verification` (run `ctest` on VM) |
| `photos_test` | `src/photos/tests/test_photos.cpp` | `PhotoDecoder` format detection & corrupt-file safety, `PhotoIndexService` recursive discovery/exclusions/empty/missing/permission-denied handling/albums/favourites, `PhotosController` viewer/file ops/wallpaper signal, and `PhotosWindow.qml` QML instantiation; CTest sets `QT_QPA_PLATFORM=offscreen` for this target only | `Needs Verification` (run `ctest` on CI / VM) |
| `audio_test` | `src/audio/tests/test_audio.cpp` | ALSA `/proc/asound/cards` hardware detection (including VirtualBox ICH AC97), unavailable audio server error handling, Browser media session detection & stale state cleanup | `Needs Verification` (run `ctest` on CI / VM) |

Run command on Ubuntu VM:
```bash
ctest --test-dir build --output-on-failure
```

The Status icons are SVG resources. On Ubuntu, scripts/install.sh installs libqt6svg6 so Qt Quick Image can decode them.
`photos_test` runs with Qt's `offscreen` QPA plugin through a target-specific CTest environment property; the `os-photos` application does not inherit this test-only setting and continues to use the system's normal graphical platform.
For the Unified Bottom Bar, compare its right-side Status section with the supplied 320x49 crop. Confirm Launcher is bottom-left, actual running windows remain centered and clickable, and Status shows Controls, battery ring, battery percentage/AC, notifications, date/time. Exercise existing routes, selected/unread states, and failed-section recovery. Loader handling is in-process only. Theme tokens apply only to this bar; other screens are intentionally not migrated.

---

## 3. Manual Integration & System Test Matrix

| Scenario | Verification Steps | Status |
| --- | --- | --- |
| **1. Early Boot & DRM Handover** | Reboot VM with `os_bootgfx=1`; verify `os-boot-renderer` hands off cleanly to `os-shell` with zero console flash. | `Needs Verification` on latest build |
| **2. Automatic Account Discovery & Login** | Verify `LoginScreen` auto-selects last/first user, Switch User works, invalid password shakes & errors, valid password opens Desktop as non-root. | `Needs Verification` on latest build |
| **3. In-Session Lock Screen** | Lock via User Menu; verify independent wallpaper, clock, Dynamic Island privacy mode, Notifications, Power menu, and password-only unlock preserving open windows. | `Needs Verification` on latest build |
| **4. Settings Launch & Sections** | Open Settings from the App Menu, desktop icon, and existing system-UI entry points; verify the window is focused and each existing section loads. | `Needs Verification` |
| **4a. OS Update Notifications** | With a newer `main` commit available, verify the desktop checker shows a commit-specific native notification; open it and confirm Settings → Update. Verify current-version and network-error cases. | `Needs Verification` |
| **5. Update Without Restart** | Commit non-runtime change (e.g. `docs/`); run update; verify `[REBOOT_REQUIRED:0]` and completion without restarting. | `Needs Verification` |
| **6. Update With Restart & Recovery** | Run update with runtime/code change; verify `[REBOOT_REQUIRED:1]`, confirm no automatic restart, choose **Restart Now**, then verify Boot → Login → Desktop and post-boot completion notification. | `Needs Verification` |
| **7. Update Failure & Rollback** | Simulate build or install failure; verify error + `/var/log/os-update.log` shown and running OS binaries preserved/restored. | `Needs Verification` |
| **8. Local Updater Safety** | Run `bash scripts/test-os-update.sh`; on an Ubuntu VM, also verify `os-update` fast-forwards only a clean configured branch and reports restart status without rebooting. | `Needs Verification` |
| **9. SSH & VT2 Recovery** | Verify `ssh -p 2222 <user>@127.0.0.1` and `Ctrl+Alt+F2` remain accessible during and after updates/restarts. | `Needs Verification` |
| **10. Face Unlock & Physical Shutter (Hardware-Dependent)** | Requires VirtualBox USB webcam passthrough (`ls /dev/video*`). Test enrollment, match/reject, closed shutter, busy camera, and password fallback. | `Needs Verification` (no webcam verified in VM yet) |

---

## 4. Known Issues & Test Environment

- **Build/Runtime Environment**: Windows (`D:\os-dev`) cannot compile or execute Linux `libdrm`/`libpam`/`eglfs_kms` binaries; all builds and CTest runs must be executed on the Ubuntu Server 24.04.5 LTS VM.
- **Previously Observed Issue (Resolved in Commit `1d3a3e0`)**: Running `systemctl restart os-shell` failed because the service unit is `os-session.service`.
- **`system_monitor_test` (`src/apps/system-monitor/tests/test_system_monitor.cpp`)**: Verifies `/proc/{stat,meminfo,loadavg,diskstats,net/dev}` and `/etc/os-release` parsing, `/proc/<pid>/stat` parsing (including parentheses/spaces), protected-PID termination guards, `ResourceHistoryManager` bounded ring-buffer and pause behaviour, `ServiceStartupMonitor` unit-name validation and output parsing, `SystemAuditEngine` diagnostics, cancellation, JSON/TXT/HTML export, deletion, and `SystemMonitorController` + `SystemMonitorWindow.qml` instantiation and timer lifecycle.
- **`control_center_test` (`src/shell/tests/test_control_center.cpp`)**: Verifies `ControlCenterController` persistence, quick actions, and `WifiService` escaped `nmcli` parsing, SSID validation, deduplication, and shared `WifiService` ↔ `ControlCenterController` state synchronization. (Note: VirtualBox VMs without an attached wireless adapter report `hardwareAvailable = false` for Wi-Fi rather than simulating networks.)
- **`control_center_ui_test` (`src/shell/tests/test_control_center_ui.cpp`)**: Loads the Control Center and its independent connectivity/media/slider modules under Qt's offscreen platform, checks the 279×454 layout and 12 grid slots, verifies the explicit no-Wi-Fi-adapter state and semantic icon mapping/resources, checks light/dark Theme fallback, and forces one slider load failure to confirm its local fallback appears while the other modules remain loaded. This verifies component-level QML fallback, not process-level isolation or physical hardware.
- **`update_checker_test` & `scripts/test-update-pipeline.sh`**: Verifies `UpdateChecker` stage/reboot/failure/rollback/log-tail reporting, controlled API fixtures for update/current-version detection and fallback-start errors, duplicate notification suppression, and the Settings → Update notification action. The script also covers corrupted SHA-256 packages, wrong architecture, anti-downgrade enforcement, tampered Ed25519 signatures, simulated install rollback preserving `/home`, and bounded recovery attempts (`MAX_RECOVERY_ATTEMPTS=2`).
- **`lockscreen_settings_test` (`src/shell/tests/test_lockscreen_settings.cpp`)**: Verifies the honest unavailable-depth fallback, settings snapshot cancellation without intermediate writes, and persistence/restoration of clock, Control Center, charging, and depth settings after Apply.

### Lock Screen manual integration checks

The unit test does not launch the shell or exercise PAM, hardware telemetry, or QML rendering. On a Linux Qt 6 target, build and run it with:

```bash
cmake -S . -B build
cmake --build build --target os-lockscreen-settings-test
ctest --test-dir build -R lockscreen_settings_test --output-on-failure
```

### Control Center UI component test

```sh
cmake -S . -B build
cmake --build build --target os-control-center-ui-test
ctest --test-dir build -R control_center_ui_test --output-on-failure
```

The test sets `QT_QPA_PLATFORM=offscreen` specifically for the CTest target. It does not change the platform used by `os-shell` and does not verify a physical Wi-Fi adapter, real Bluetooth/audio devices, brightness hardware, or visual appearance on the target desktop.

Also manually verify the existing Settings → Lock Screen page: select a wallpaper and confirm its preview updates; Apply, Cancel, and navigate away with unapplied changes; exercise clock style, position, font, size, date/time formats and reload the shell; check that unsupported Depth Effect reports unavailable; toggle Control Center visibility separately from its locked-access permission; check battery state with and without available telemetry; hide notification previews and sensitive content; then lock and unlock using the normal password/PAM path. These UI, hardware, and reboot-persistence checks require a running target and are not covered by the unit test.

For the current Lock Screen continuation, `git diff --check` passed. The project build and CTest suite were **NOT TESTED**: this Windows environment has no CMake/Qt toolchain and WSL is not installed. The manual UI, lock/unlock, hardware, and reboot checks above are also **NOT TESTED** here.

### Settings and update-notification audit

The source audit traced the Settings launch failure to the Update page edit in commit `309b98b`: a `Text`-only `lineHeight` property and an extra closing brace remained after the log panel was changed to a `Row`, making the Settings QML component invalid. The malformed tail has been removed. `SettingsWindow.qml` now keeps the native window shell separate from the lazily loaded existing section content, so a content-component load error leaves the Settings window open with an error message. `DesktopScreen.openSettingsWindow()` also logs component/create errors. The six conditional lock-screen anchors use `undefined` when inactive so they do not activate conflicting anchors.

#### Settings launch follow-up (2026-12-10)

The reported VM was rebuilt from commit `2dde2cb`, which predates the uncommitted Settings QML correction in this worktree. That build therefore still contains the malformed Settings component. In that version, `DesktopScreen.openSettingsWindow()` only created a window when `Qt.createComponent()` returned `Component.Ready`; other statuses were silently ignored, explaining why the click produced no Settings-specific logs or window. The current worktree preserves the native window/section UI, removes the malformed QML tail, registers the split content QML resource, and adds click-to-window diagnostics. These changes have **NOT BEEN BUILT OR RUNTIME-TESTED** on the VM. The existing SSH attempt still returns `Permission denied (publickey,password)`; no SSH configuration was changed.

The reported `Screen dtor`/GBM cursor/DRM close lines occur as the authenticated greeter `QGuiApplication` exits. Source tracing shows the supervisor waits for greeter exit before granting device-node access to the authenticated user and starting a new non-root desktop process; the DRM close at this boundary is expected. The supervisor retains the PAM session and waits for the desktop, then restores device ownership only after that wait. Added exec/wait exit logging and a Main.qml screen-loader error log to distinguish expected greeter teardown from actual desktop launch/load failures. The optional `pam_gnome_keyring.so` line was stale and unused; it has been removed, while Unix PAM authentication, account checks, and session modules remain unchanged.

The update checker is constructed for the desktop stage, checks GitHub shortly after startup and periodically, and routes a new commit notification to Settings → Update. The notification manager intentionally suppresses visible previews while Do Not Disturb is enabled but retains them in Notification Center history. Source inspection also found that a failed-to-start `git` fallback emitted no `finished` signal; this left the checker permanently busy after an API/network failure. The fallback now reports start failures and has a bounded timeout. These are source-level findings; target runtime logs were not available in this environment, so they do not establish which condition was active on the user's VM.

`git diff --check` passed for the source audit. Controlled update-check and notification-navigation tests were added but are **NOT TESTED**. CMake configuration/build and CTest could not run because `cmake` is not installed; QML loading, repeated Settings open/close, desktop notification display, actual GitHub update detection, and the boot/login flow are also **NOT TESTED** here. WSL is not installed. The VM's complete post-login journal was not provided, so source can establish the intended handoff ordering but cannot confirm the desktop process actually starts or remains alive on that VM.

### Ubuntu VM runtime verification attempt

On 2026-12-09 and again on 2026-12-10, TCP connectivity to `127.0.0.1:2222` succeeded, but non-interactive SSH as `os` was rejected with `Permission denied (publickey,password)`. The existing SSH workflow was tried once for this Settings-only task; no SSH configuration or credentials were changed. No source was transferred, no VM checkout/configuration was changed, and no VM build, installation, reboot, Settings window, Update section, section-navigation, or close/reopen test was performed. Local CMake/CTest and QML tooling are unavailable on the Windows host. The source correction is therefore **NOT TESTED** on the target and must not be treated as runtime-verified.

Authorize SSH without sharing the VM password: generate a local key with `ssh-keygen -t ed25519 -f "$env:USERPROFILE\.ssh\os-dev-vm"` in Windows PowerShell, then append the contents of `os-dev-vm.pub` to `/home/os/.ssh/authorized_keys` from the VirtualBox console (create `.ssh` with mode `0700`, append rather than replace, then set `authorized_keys` to `0600`). Confirm `ssh -i "$env:USERPROFILE\.ssh\os-dev-vm" -p 2222 os@127.0.0.1` succeeds.

Transfer the complete current workspace, including its Git metadata and untracked files, to a new VM directory rather than replacing an existing checkout:

```powershell
$bundle = Join-Path $env:TEMP "os-dev-runtime-verify.tar.gz"
tar.exe -czf $bundle -C D:\ os-dev
scp.exe -i "$env:USERPROFILE\.ssh\os-dev-vm" -P 2222 $bundle os@127.0.0.1:/home/os/os-dev-runtime-verify.tar.gz
```

```bash
test ! -e "$HOME/os-dev-runtime-verify" || { echo "Destination already exists; choose a fresh path."; exit 1; }
mkdir -m 700 "$HOME/os-dev-runtime-verify"
tar -xzf "$HOME/os-dev-runtime-verify.tar.gz" -C "$HOME/os-dev-runtime-verify" --strip-components=1
cd "$HOME/os-dev-runtime-verify"
git status --short
```

Review the copied diff and target configuration before installation. `cmake --install` in the project installer installs the repository's `os.conf` and `desktop.conf`; back up and restore the VM's existing versions around installation so their local settings are retained. Also review the existing PAM and `os-session.service` files before accepting their updated OS-managed versions.

Run the VM-side checks from the confirmed copied checkout:

```bash
cd <confirmed-existing-source-checkout>
git status --short
cmake -S . -B build
cmake --build build --parallel
ctest --test-dir build --output-on-failure
git diff --check
sudo cp -a /etc/os/os.conf "$HOME/os.conf.before-os-dev-runtime-verify"
sudo cp -a /etc/os/desktop.conf "$HOME/desktop.conf.before-os-dev-runtime-verify"
sudo ./scripts/install.sh
sudo cp -a "$HOME/os.conf.before-os-dev-runtime-verify" /etc/os/os.conf
sudo cp -a "$HOME/desktop.conf.before-os-dev-runtime-verify" /etc/os/desktop.conf
sudo systemctl reboot
```

After reboot, test valid and invalid login, then collect evidence:

```bash
systemctl show os-session.service -p ActiveState -p SubState -p MainPID -p NRestarts -p ExecMainStatus
sudo journalctl -u os-session.service -b --no-pager
ps -eo pid,ppid,uid,stat,etime,args | grep -E '[o]s-shell|[o]s-session'
stat -c '%A %U:%G %n' /dev/dri/card0 /dev/tty1
```

During the active desktop session, verify `/dev/dri/card0` and `/dev/tty1` are accessible to the logged-in user; after logout, verify ownership is restored. From the logged-in desktop, test both valid and invalid login, App Menu, another application, and Settings open → section navigation → close → reopen repeatedly. Record these GUI observations separately; the journal and successful compilation alone do not verify rendering or interactivity.



### Wi-Fi verification

The `control_center_test` covers Wi-Fi scan parsing, SSID validation, safe volatile-profile argument construction, stdin password-file formatting, authentication/D-Bus/permission error messages, Ethernet-only adapter output, multiple-adapter connected-first selection, active SSID resolution and missing-SSID fallback, service/radio/scanning/network/disconnected/connecting/connected status text, asynchronous scan success/failure cleanup, connection success/failure cleanup, stale-scan suppression after a connection operation, and shared backend state. Run the full suite with `ctest --test-dir build --output-on-failure`. On the Ubuntu VM, separately verify `systemctl is-active NetworkManager`, `nmcli general status`, and `nmcli device status`; record adapter types with `nmcli -t -f DEVICE,TYPE,STATE device`. If no `TYPE=wifi` device is exposed (common in VirtualBox), physical scanning and connection workflows are **NOT TESTED**. Do not simulate hardware or report physical Wi-Fi as verified. Scan, secured-connect, disconnect, and real adapter/driver checks require a passed-through or physical wireless adapter.
