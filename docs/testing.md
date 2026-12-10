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
| `photos_test` | `src/photos/tests/test_photos.cpp` | `PhotoDecoder` format detection & corrupt-file safety, `PhotoIndexService` recursive discovery/exclusions/empty/missing/permission-denied handling/albums/favourites, `PhotosController` viewer/file ops/wallpaper signal, and `PhotosWindow.qml` QML instantiation | `Needs Verification` (run `ctest` on CI / VM) |
| `audio_test` | `src/audio/tests/test_audio.cpp` | ALSA `/proc/asound/cards` hardware detection (including VirtualBox ICH AC97), unavailable audio server error handling, Browser media session detection & stale state cleanup | `Needs Verification` (run `ctest` on CI / VM) |

Run command on Ubuntu VM:
```bash
ctest --test-dir build --output-on-failure
```

---

## 3. Manual Integration & System Test Matrix

| Scenario | Verification Steps | Status |
| --- | --- | --- |
| **1. Early Boot & DRM Handover** | Reboot VM with `os_bootgfx=1`; verify `os-boot-renderer` hands off cleanly to `os-shell` with zero console flash. | `Needs Verification` on latest build |
| **2. Automatic Account Discovery & Login** | Verify `LoginScreen` auto-selects last/first user, Switch User works, invalid password shakes & errors, valid password opens Desktop as non-root. | `Needs Verification` on latest build |
| **3. In-Session Lock Screen** | Lock via User Menu; verify independent wallpaper, clock, Dynamic Island privacy mode, Notifications, Power menu, and password-only unlock preserving open windows. | `Needs Verification` on latest build |
| **4. Update Without Reboot** | Commit non-runtime change (e.g. `docs/`); run `os-apply-update`; verify `[REBOOT_REQUIRED:0]` and `"Update completed"` without rebooting. | `Needs Verification` |
| **5. Update With Reboot & Recovery** | Run update with runtime/code change; verify `[REBOOT_REQUIRED:1]`, automatic reboot, Boot → Login → Desktop, and post-boot `"OS Update Completed"` notification. | `Needs Verification` |
| **6. Update Failure & Rollback** | Simulate build or install failure; verify no automatic reboot, error + `/var/log/os-update.log` shown, and running OS binaries preserved/restored. | `Needs Verification` |
| **7. SSH & VT2 Recovery** | Verify `ssh -p 2222 <user>@127.0.0.1` and `Ctrl+Alt+F2` remain accessible during and after updates/reboots. | `Needs Verification` |
| **8. Face Unlock & Physical Shutter (Hardware-Dependent)** | Requires VirtualBox USB webcam passthrough (`ls /dev/video*`). Test enrollment, match/reject, closed shutter, busy camera, and password fallback. | `Needs Verification` (no webcam verified in VM yet) |

---

## 4. Known Issues & Test Environment

- **Build/Runtime Environment**: Windows (`D:\os-dev`) cannot compile or execute Linux `libdrm`/`libpam`/`eglfs_kms` binaries; all builds and CTest runs must be executed on the Ubuntu Server 24.04.5 LTS VM.
- **Previously Observed Issue (Resolved in Commit `1d3a3e0`)**: Running `systemctl restart os-shell` failed because the service unit is `os-session.service`.
- **`system_monitor_test` (`src/apps/system-monitor/tests/test_system_monitor.cpp`)**: Verifies `/proc/{stat,meminfo,loadavg,diskstats,net/dev}` and `/etc/os-release` parsing, `/proc/<pid>/stat` parsing (including parentheses/spaces), protected-PID termination guards, `ResourceHistoryManager` bounded ring-buffer and pause behaviour, `ServiceStartupMonitor` unit-name validation and output parsing, `SystemAuditEngine` diagnostics, cancellation, JSON/TXT/HTML export, deletion, and `SystemMonitorController` + `SystemMonitorWindow.qml` instantiation and timer lifecycle.
- **`control_center_test` (`src/shell/tests/test_control_center.cpp`)**: Verifies `ControlCenterController` persistence, quick actions, and `WifiService` escaped `nmcli` parsing, SSID validation, deduplication, and shared `WifiService` ↔ `ControlCenterController` state synchronization. (Note: VirtualBox VMs without an attached wireless adapter report `hardwareAvailable = false` for Wi-Fi rather than simulating networks.)
- **`update_checker_test` & `scripts/test-update-pipeline.sh`**: Verifies `UpdateChecker` stage/reboot/failure/rollback/log-tail reporting plus failure-injection checks for corrupted SHA-256 packages, wrong architecture, anti-downgrade enforcement, tampered Ed25519 signatures, simulated install rollback preserving `/home`, and bounded recovery attempt limits (`MAX_RECOVERY_ATTEMPTS=2`).
- **`lockscreen_settings_test` (`src/shell/tests/test_lockscreen_settings.cpp`)**: Verifies the honest unavailable-depth fallback, settings snapshot cancellation without intermediate writes, and persistence/restoration of clock, Control Center, charging, and depth settings after Apply.

### Lock Screen manual integration checks

The unit test does not launch the shell or exercise PAM, hardware telemetry, or QML rendering. On a Linux Qt 6 target, build and run it with:

```bash
cmake -S . -B build
cmake --build build --target os-lockscreen-settings-test
ctest --test-dir build -R lockscreen_settings_test --output-on-failure
```

Also manually verify the existing Settings → Lock Screen page: select a wallpaper and confirm its preview updates; Apply, Cancel, and navigate away with unapplied changes; exercise clock style, position, font, size, date/time formats and reload the shell; check that unsupported Depth Effect reports unavailable; toggle Control Center visibility separately from its locked-access permission; check battery state with and without available telemetry; hide notification previews and sensitive content; then lock and unlock using the normal password/PAM path. These UI, hardware, and reboot-persistence checks require a running target and are not covered by the unit test.

For the current Lock Screen continuation, `git diff --check` passed. The project build and CTest suite were **NOT TESTED**: this Windows environment has no CMake/Qt toolchain and WSL is not installed. The manual UI, lock/unlock, hardware, and reboot checks above are also **NOT TESTED** here.
Wi-Fi unit coverage checks volatile profile command construction, stdin secret formatting, and classification of permission, D-Bus, and generic command errors. Run `ctest --test-dir build --output-on-failure` for the full suite. On the Ubuntu VM, separately verify `systemctl is-active NetworkManager`, `nmcli general status`, and `nmcli device status`; record adapter types with `nmcli -t -f DEVICE,TYPE,STATE device`. If no `TYPE=wifi` device is exposed (common in VirtualBox), physical scanning and connection workflows are **NOT TESTED**. Do not simulate hardware or report physical Wi-Fi as verified. Scan, secured-connect, disconnect, and real adapter/driver checks require a passed-through or physical wireless adapter.
