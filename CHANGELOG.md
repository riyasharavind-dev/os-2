# Changelog

All notable changes to **Project OS (`os-2`)** are documented in this file.

## [Unreleased]

### Fixed & Hardened
- **WifiService Qt 6 Container Conversion & Production Update Pipeline**:
  - Fixed `WifiService.cpp:188` converting `QMap<QString, QVariantMap>::values()` directly to `QVariantList` (`QList<QVariant>`).
  - Added prebuilt release packaging (`scripts/build-release-package.sh`), manifest + SHA-256 + Ed25519 verification (`scripts/verify-package.sh`), post-update health checks (`scripts/os-health-check.sh`), bounded persistent snapshot rollback (`scripts/os-rollback.sh`), failure-injection tests (`scripts/test-update-pipeline.sh` + `test_update_checker.cpp`), and inline log/health/rollback diagnostics in `UpdateChecker` & `SettingsWindow.qml`.
- **Photos App Menu Launch & Empty Gallery Fix**:
  - Fixed non-existent `SearchBar` properties (`query`, `onQueryEdited`, `onCleared`) in `qml/apps/PhotosWindow.qml` that prevented `PhotosWindow.qml` from loading when launched from App Menu (`text` / `onTextChanged`), and added explicit `Component.Error` logging/notification in `DesktopScreen.qml`.
  - Added branded `"No photos yet"` empty state with `"Open Folder"` action and scanning indicator in `PhotosWindow.qml`, plus `QQmlComponent` instantiation and empty/missing/permission-denied directory tests in `test_photos.cpp`.
- **Authoritative Build, CI Release Gate & Transactional Update Pipeline**:
  - Fixed `test_browser_and_index.cpp` calling `BrowserController::webEngineEnabled()` without an object instance (`browser.webEngineEnabled()`).
  - Added unified release-readiness script `scripts/verify-release.sh` (wrapped by `scripts/build.sh`) and `.github/workflows/ci.yml` to run clean CMake builds, `ctest`, `DESTDIR` staged install validation, doc link checks, and simulated rollback tests on every push/PR to `main`.
  - Extended `scripts/apply-update.sh` backup/rollback to include `/usr/share/applications/os-*.desktop`, guarded `apt-get` auto-provisioning to root runs, and updated `UpdateChecker` to report the exact failing stage in `errorMessage` and `updateStageText` (with `testFailureStageReporting` in `test_update_checker.cpp`).
- **Qt WebEngine Primary Rendering & Auto-Provisioning**:
  - Updated `scripts/apply-update.sh` (`[STAGE:10]` & `[STAGE:45]`) to install `qt6-webengine-dev` and `qml6-module-qtwebengine-quick` when absent and clear stale `CMakeCache.txt` entries so `OS_HAS_WEBENGINE=1` is enabled instead of falling back to `Qt6::Network` (`Links on Page` + Google's JS redirect stub).
  - Updated `WebEngineTabView.qml` to share `WebEngineProfile::defaultProfile()` across normal tabs (avoiding per-tab `storageName` profile lock conflicts), enable `settings.pluginsEnabled`, and log `LoadFailedStatus` errors; updated `BrowserWindow.qml` to gate the `Links on Page` fallback behind `!browserController.webEngineEnabled` and surface explicit QML `Loader.Error` diagnostics.
- **Production Browser Fixes (Google Default Search, Per-Tab WebEngine, Download Guard & Settings)**:
  - Switched default Browser search engine to **Google** (`https://www.google.com/search?q=...`) with clean URL vs query separation, `Keys.onReturnPressed`/`onEnterPressed` event acceptance (`event.accepted = true`), and configurable Google/DuckDuckGo/Bing selection.
  - Upgraded `BrowserWindow.qml` and `WebEngineTabView.qml` to instantiate per-tab `WebEngineView` instances (`Repeater` over tabs), interactive site permission prompts, pause/resume/cancel download controls, Private Browsing (`offTheRecord` `WebEngineProfile`), and a **Browser Settings** panel (default search engine, Private Browsing toggle, Clear History, Clear Cookies & Cache, Downloads path).
  - Eliminated accidental `download.bin` saves on search queries/search URLs (`BrowserController::downloadUrl` guard + removal of the address-bar Download button) and excluded `.crdownload` alongside `.part` incomplete downloads from `FileIndexService`.
- **Deterministic CTest Suite & Reliable Updater Pipeline**:
  - Fixed synthetic face contrast in `biometric_auth_test` (`src/shell/tests/test_biometric_auth.cpp`) so `detectFaceRegion` passes deterministically (`meanEdge >= 3.2`), resolving `Update failed (exit 8): Errors while running CTest`.
  - Hardened `scripts/apply-update.sh` with pre-flight disk space (`>= 256 MB`) and toolchain checks, explicit `Building` (`[STAGE:45]`) and `Testing` (`[STAGE:60]`) phases, `Verifying` (`[STAGE:90]`), and CTest failure surfacing in `UpdateChecker.cpp`.
### Added
- **Lock Screen Depth Effect, Editorial Clock & Customizable Elements (`DepthEffectService`, `LockScreenSettings`, `LockScreen.qml`, `SettingsWindow.qml`)**:
  - Added an explicit `DepthEffectService` fallback: this build has no semantic subject-segmentation backend, so it leaves wallpapers untouched and reports Depth Effect as unavailable instead of treating color contrast as a detected subject.
  - Extended `LockScreenSettings`, `LockScreen.qml`, and the existing Settings → Lock Screen page with staged Live Preview (`Apply` / `Cancel`), wallpaper selection, clock style/position/font/size/date-time formats, and controls for Control Center icon/access, real battery state, and notification privacy/layout. Added `lockscreen_settings_test`.
- **Control Center Redesign, Shared `WifiService`, and Centralized Settings (`ControlCenter.qml`, `SettingsWindow.qml`, `WifiService`)**:
  - Redesigned `ControlCenter.qml` with a translucent dark-glass bento layout, vertical Volume & Brightness sliders, 4-column Quick Settings grid, and an Expanded Wi-Fi Panel (`Nearby networks`, scanning indicator, inline password entry, and `More Wi-Fi settings` link).
  - Added asynchronous `WifiService` (`src/shell/WifiService.{hpp,cpp}`) backed by NetworkManager (`nmcli`) and shared between `ControlCenterController` and `SettingsWindow.qml` (`Network & Wi-Fi` section) as a single source of truth, plus search-ready centralized Settings navigation and `control_center_test` Wi-Fi synchronization coverage.
- **Native OS System Monitor (`src/apps/system-monitor/`, `qml/apps/SystemMonitorWindow.qml`)**:
  - Added modular `os_system_monitor` library, standalone `os-system-monitor` executable, App Menu registration (`config/applications/os-system-monitor.desktop`), and single-instance `DesktopScreen.qml` window integration (`X-OS-Internal=system-monitor`) that stops polling immediately on close.
  - Implemented real `/proc`, `/sys`, `QStorageInfo`, `QNetworkInterface`, and DRM/EGL telemetry (`SystemMetricsProvider`), safe `/proc/<pid>` process management with protected-PID guards (`ProcessManager`), bounded live performance graphs (`ResourceHistoryManager`), lazy `systemctl` & autostart inspection (`ServiceStartupMonitor`), and cancellable on-demand system audits with JSON/TXT/HTML export and report comparison (`SystemAuditEngine`), plus `system_monitor_test`.
- **Settings → Sound, Media Session Detection & Volume HUD**:
  - Added **Settings → Sound** in `SettingsWindow.qml` (output device selection, Test Sound, master volume/mute, per-application audio stream sliders/mute, and ALSA/PipeWire/WirePlumber service diagnostics & restart).
  - Added Browser + MPRIS media-session detection in `AudioManager`, `WebEngineTabView.qml` (`recentlyAudible` + HTML5 play/pause toggle + cleanup on tab close), and `ControlCenter.qml` Media card, plus `playerctl` auto-provisioning in `apply-update.sh` and an OS-native Volume HUD overlay in `DesktopScreen.qml`.
- **Standalone Browser `AddressResolver` & Start Page Integration**:
  - Ported `AddressResolver` (`src/shell/AddressResolver.{hpp,cpp}`) from `D:\browser` to Qt6 (`QRegularExpression`, `Qt::SkipEmptyParts`) with IPv4, `localhost`, domain+path, and URL-encoded search resolution, wired into `BrowserController` and `test_browser_and_index.cpp`.
  - Integrated `D:\browser`'s interactive Start Page search card into `BrowserWindow.qml` while preserving `Qt6::WebEngineQuick` (`WebEngineTabView.qml`), `Screen.qml` window management, and centralized `FileIndexService` `Downloads` for EGLFS/KMS compatibility.
- **System-Wide OS Audio Infrastructure (`src/audio/`, PipeWire + WirePlumber + ALSA)**:
  - Added `os_audio` library (`AudioManager.{hpp,cpp}`) and `audio_test` (`src/audio/tests/test_audio.cpp`) for ALSA hardware detection (`/proc/asound/cards`), PipeWire/WirePlumber/`pipewire-pulse` user-session monitoring & recovery, master volume/mute, output/input device switching, per-application audio streams (`sink-inputs` volume & mute), and test playback.
  - Enabled `-session optional pam_systemd.so` in `config/pam/os-login` and `DBUS_SESSION_BUS_ADDRESS` + `PULSE_RUNTIME_PATH` in `SessionManager::applyChildProcessCredentials()` so PipeWire/WirePlumber start in the non-root user session for Chromium/WebEngine and all OS apps.
  - Integrated `audioManager` into `ControlCenter.qml` (master volume, output/input routing, per-app volume streams, Test Sound, Restart Audio), `DesktopScreen.qml` (keyboard volume keys), and `scripts/apply-update.sh` (`pipewire`, `pipewire-pulse`, `wireplumber`, `pipewire-alsa`, `libspa-0.2-modules`, `pulseaudio-utils`, `alsa-utils`).
- **Native OS Photos Gallery & Viewer (`src/photos/`, `PhotosWindow.qml`, `os-photos`)**:
  - Added independent `os_photos` module (`PhotoDecoder`, `PhotoThumbnailProvider`, `PhotoIndexService`, `PhotosController`) and standalone `os-photos` binary, registered via `config/applications/os-photos.desktop` with image MIME associations.
  - Implemented Gallery Home (chronological date groups `Today`/`Yesterday`/`MMMM yyyy`, **Photos**, **Albums**, **Recent**, **Favourites**, search, custom folders, async cached thumbnails) and Full Image Viewer (zoom/pan/fit/1:1/rotate/prev-next/fullscreen/slideshow/GIF animation/drag-and-drop/shortcuts/rename/copy/delete/metadata/**Set as Desktop Wallpaper**).
  - Integrated `FilesController::openFile()` image association to open Photos directly into the viewer, `ShellController::setDesktopWallpaper()`, and `photos_test` in `CTest`.
- **OS Control Center (`ControlCenter.qml`, `ControlCenterController`)**:
  - Added right-edge `ControlCenter.qml` matching `NotificationCenter.qml` dimensions (`340px`), `18px` radius, frosted glass gradient, borders, animations, outside-click/Escape dismissal, and scrollable layout, wired to `ControlBar` Controls & Wi-Fi icons in `DesktopScreen.qml`.
  - Added `ControlCenterController` (`src/shell/ControlCenterController.{hpp,cpp}`) with real Linux system integration (`nmcli`, `bluetoothctl`, `sysfs` backlight/net/bluetooth/iio, `pactl`/`wpctl`, `playerctl`, `powerprofilesctl`, `BatteryMonitor`, `NotificationManager` Do Not Disturb, `ShellController::lockScreen`, Screenshot & Screen Recording), inline expandable sub-views (Wi-Fi, Bluetooth, Audio, Battery), persistent **Edit Quick Actions** (`QSettings`), and honest hardware-unavailable feedback.
  - Added `control_center_test` (`src/shell/tests/test_control_center.cpp`) to `CTest` and updated engineering documentation.
- **Qt WebEngine & DuckDuckGo Search Integration in Browser**:
  - Added optional `Qt6::WebEngineQuick` detection (`OS_HAS_WEBENGINE`) in `CMakeLists.txt`, `main.cpp` (`QtWebEngineQuick::initialize()`), and `WebEngineTabView.qml` for full HTML5/CSS/JS/HTTPS rendering and `WebEngineDownloadRequest` streaming into XDG `Downloads`.
  - Added clean `isDirectUrl()` vs `buildSearchUrl()` separation with DuckDuckGo default search (configurable for Google and Bing) and special-character encoding in `BrowserController`, WebEngine JS console & SSL error logging, `AllowPersistentCookies`, `--disable-dev-shm-usage`, and clean `urlField` focus handling.
- **Native OS Browser & Centralized File Categorization**:
  - Added `BrowserController` (`src/shell/BrowserController.{hpp,cpp}`), `BrowserWindow.qml`, and `config/applications/os-browser.desktop` with multi-tab browsing, URL/search navigation, and streaming downloads into XDG `Downloads` (`.part` staging, unique filenames, no auto-execution).
  - Added `FileIndexService` (`src/shell/FileIndexService.{hpp,cpp}`) integrated with `FilesController` so files downloaded once into `Downloads` appear in **Videos**, **Music**, **Documents**, and **Pictures** without physical duplication.
  - Added `browser_and_index_test` (`src/shell/tests/test_browser_and_index.cpp`) and updated engineering docs.
- **Windows 11-Style Screen Window & File Manager Redesign**:
  - Redesigned `Screen.qml` (`qml/components/Screen.qml`) with Windows 11 window chrome (left-aligned icon + title, right-aligned Minimize, Maximize/Restore, and red-hover Close caption buttons).
  - Redesigned `FilesWindow.qml` to match Windows 11 File Explorer (Command toolbar, Navigation/Address bar, reused `SearchBar.qml` with `lightStyle: true` scoped to current folder, left navigation pane, and **This PC** view with `Folders (6)` + `Devices and drives`).
- **Island Charging Animation**:
  - Added `chargingStarted()` and `chargingStopped()` edge-triggered signals to `BatteryMonitor` (`src/shell/BatteryMonitor.{hpp,cpp}`).
  - Added charging animation inside `Island.qml` (`"Charging"`, percentage, pulsing green lightning bolt) strictly within the existing `136x30` Island dimensions across both Desktop and Lock/Login Screen, stopping cleanly on charger disconnect.
- **Unified Bottom Control Panel & Battery Integration**:
  - Merged Top and Bottom Control Bars into a single edge-aligned bottom taskbar (`ControlBar.qml`, `DesktopScreen.qml`) with Launcher + running apps on the left and Control Center on the right (Search removed from Control Center).
  - Added `BatteryMonitor` (`src/shell/BatteryMonitor.{hpp,cpp}`) reading `/sys/class/power_supply`, circular battery ring + external percentage in the bottom panel, **Settings → Battery** (`SettingsWindow.qml`), and `battery_monitor_test` (`CTest`).
- **Complete File Manager (`File Manager`)**:
  - Renamed *Files* to **File Manager** across `config/applications/os-files.desktop`, `FilesWindow.qml`, `DesktopScreen.qml`, and `FilesController.cpp`.
  - Added **Trash** and **Storage / Devices** sidebar support, Back/Forward/Up, editable Address bar, Search, Grid/List view switch, Sort options (Name/Size/Date/Type), folder & file-type icons, multi-file selection, drag-and-drop moves, right-click context menu, New Folder, Rename, Copy/Cut/Paste, Move, Trash/Restore, Properties, Open With, and Safe USB Eject (`StorageMonitor::ejectVolume`).
  - Added `files_controller_test` (`src/shell/tests/test_files_controller.cpp`) and updated engineering docs.
- **Face Unlock and Security & Privacy System**:
  - `BiometricAuthManager` (`src/shell/BiometricAuthManager.{hpp,cpp}`) with Linux V4L2 camera detection, physical privacy shutter / dark-frame handling, local face detection & temporal liveness checks, `0600` SHA-256 protected templates (`~/.local/share/os-biometrics/`), 5-attempt lockout protection, and security activity logging.
  - `PamAuthenticator::verifyAccount()` (`pam_acct_mgmt`) and `--auth-fd` `\x01BIO:` supervisor verification in `main.cpp` and `ShellController::completeBiometricUnlock()`.
  - **Settings → Security & Privacy** (`SettingsWindow.qml`) with Authentication Methods, Face Recognition setup/re-enroll/remove wizard, Login Protection, Camera & Privacy, and Security Activity.
  - Rounded-square face-scanning animation states in `Island.qml` and camera-unavailable Retry / Use Password fallback in `LockScreen.qml`.
  - `biometric_auth_test` (`src/shell/tests/test_biometric_auth.cpp`) + `ADR-0006` and updated security/design/technical/operations/testing documentation.
- **Engineering Documentation System**: Structured documentation under [docs/README.md](docs/README.md), including Architecture Decision Records ([docs/adr/README.md](docs/adr/README.md)), Technical Reference, Security, Testing, Operations, Release Notes, and End-User Guide.
- **Reliable OTA Update & Automatic Reboot Flow** (`1d3a3e0`):
  - Pre-install verification, `ctest` validation, ELF checks, `/var/cache/os-update/backup` rollback protection, and `/var/log/os-update.log` logging in `os-apply-update`.
  - Reboot requirement detection (`[REBOOT_REQUIRED:0|1]`), controlled `systemctl reboot` via `UpdateChecker`, and post-boot `OS_BUILD_COMMIT` verification against `/var/lib/os-update/pending-verification`.
  - `update_checker_test` CTest unit test suite (`src/shell/tests/test_update_checker.cpp`).
- **Upgraded Login & Lock Screen Experience** (`83073db`, updated):
  - Automatic local user account discovery (`UserAccounts`), password-only login/unlock, and Switch User support.
  - Both boot `LoginScreen.qml` and in-session `LockScreen.qml` now share Lock Screen wallpaper (`LockScreenSettings` with last-user config loading for the greeter), large digital clock/date, continuous `#000000` Dynamic Island with privacy masking, bottom-left Notification drawer, Power menu (Sleep, Restart, Shut Down), and **Settings → Lock Screen**.
- **Top & Bottom Control Bars, Full-Screen Launcher & Universal Search**:
  - Split system controls into Top Control Bar (`ControlBar.qml`) and Launcher + running applications into Bottom Control Bar (`BottomControlBar.qml`).
  - Full-screen `.desktop`-driven Launcher (`AppMenu.qml`, `AppRegistry`) with fixed top-left Universal Search (`SearchBar.qml`, `SearchService`).

### Changed
- Removed premature `systemctl restart os-session.service` from inside `scripts/apply-update.sh` so updates finish cleanly before rebooting.
- Updated root [README.md](README.md) and [docs/architecture.md](docs/architecture.md) to reflect the current architecture.

## [0.1.0] - Initial Milestone Foundation
- Privilege-separated `os-shell` (root supervisor + `--greeter` + non-root `--desktop`) on Qt 6 `eglfs_kms`.
- Early-boot `os-boot-renderer` (`libdrm` dumb buffers) and `os-minimal` Plymouth fallback.
- Core libraries (`os_common`, `os_display`, `os_auth`, `os_session`, `os_wallpaper`) and `os-display-probe`.
