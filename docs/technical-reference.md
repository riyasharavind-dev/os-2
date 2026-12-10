# D. Technical Reference

## 1. Source Code Organization

```text
D:\os-dev/
├── CMakeLists.txt              # Top-level CMake (C++20, Qt6, libdrm, PAM, install rules)
├── config/                     # Default os.conf, desktop.conf, PAM os-login, .desktop files
├── docs/                       # Engineering & user documentation
├── include/os/                 # Public C++ headers (auth, bootgfx, common, display, session, wallpaper)
├── initramfs/                  # initramfs-tools hook and init-top script for os-boot-renderer
├── plymouth/os-minimal/        # Fallback Plymouth theme
├── qml/                        # QML UI (Main, boot, login, desktop, apps, components, probe)
├── scripts/                    # build.sh, install.sh, uninstall.sh, apply-update.sh, boot scripts
├── src/
│   ├── auth/                   # os_auth (PamAuthenticator, PamSessionHandle)
│   ├── bootgfx/                # os_bootgfx_core, os_bootgfx_drm, os-boot-renderer, tests
│   ├── common/                 # os_common (Config, Logger)
│   ├── display/                # os_display (DisplayManager)
│   ├── probe/                  # os-display-probe
│   ├── session/                # os_session (SessionManager)
│   ├── shell/                  # os-shell (main.cpp, controllers, models, shell.qrc, tests)
│   └── wallpaper/              # os_wallpaper (WallpaperManager)
└── systemd/                    # os-session.service.in template
```

---

## 2. C++ Modules & QML Context Properties

### Core Libraries (`include/os/`)
- `os::common::Config` & `Logger` (`include/os/common/Config.hpp`, `Logger.hpp`)
- `os::display::DisplayManager` (`include/os/display/DisplayManager.hpp`): `probeDrm()`, `checkTtyAccess()`, `activateVt()`, `setVtGraphicsMode()`, `grantDisplayAccess()`, `restoreDisplayAccess()`.
- `os::auth::PamAuthenticator` & `PamSessionHandle` (`include/os/auth/PamAuthenticator.hpp`): `authenticate()`, `openSession()`, `closeSession()`.
- `os::session::SessionManager` (`include/os/session/SessionManager.hpp`): `beginSession()`, `endSession()`, `applyChildProcessCredentials()`.
- `os::wallpaper::WallpaperManager` (`include/os/wallpaper/WallpaperManager.hpp`): Wallpaper resolution & QML URL.
- `os::bootgfx::BootRenderer` & `DrmDisplayBackend` (`include/os/bootgfx/BootRenderer.hpp`, `DrmDisplayBackend.hpp`).

### QML Context Properties Exposed by `os-shell` (`src/shell/main.cpp`)
| Context Name | C++ Class | Responsibility |
| --- | --- | --- |
| `shellController` | `os::shell::ShellController` | Stage state, PAM login/unlock IPC, lock screen state, clock text, power actions |
| `appRegistry` | `os::shell::AppRegistry` | Dynamic `.desktop` app discovery (`QFileSystemWatcher`) and launching |
| `searchService` | `os::shell::SearchService` | Modular `ISearchProvider` query engine (apps) |
| `storageMonitor` | `os::shell::StorageMonitor` | Block/mounted storage monitoring, partition/USB capacity, and `ejectVolume()` |
| `batteryMonitor` | `os::shell::BatteryMonitor` | Real `/sys/class/power_supply` battery percentage, status, and hardware telemetry |
| `fileIndexService` | `os::shell::FileIndexService` | Centralized XDG Downloads & single-file smart categorization (`videos`, `music`, `documents`, `pictures`) |
| `filesController` | `os::shell::FilesController` | File Manager navigation, search, sort, selection, trash, and file operations |
| `browserController` | `os::shell::BrowserController` | Multi-tab HTTP/HTTPS browser and centralized streaming download manager |
| `notificationManager` | `os::shell::NotificationManager` | Island preview queue + Notification Center history + action navigation |
| `userAccounts` | `os::shell::UserAccounts` | Local user discovery (`/etc/passwd`) and avatar resolution |
| `lockScreenSettings` | `os::shell::LockScreenSettings` | Lock Screen wallpaper & privacy/clock/control persistence |
| `biometricAuth` | `os::shell::BiometricAuthManager` | V4L2 camera probe/capture, face enrollment/matching, liveness, lockout & activity log |
| `updateChecker` | `os::shell::UpdateChecker` | Desktop-stage GitHub `main` check, commit comparison and notification signal, `os-apply-update` runner, reboot trigger, post-boot verify |

During a desktop session, `UpdateChecker` checks shortly after startup and every 60 seconds. A new commit emits its short SHA and first-line message; `main.cpp` sends a native Island/Notification Center notification whose action opens Settings → Update. Do Not Disturb suppresses the Island preview while retaining the notification in history. If the API fails, the checker falls back to `git ls-remote`; fallback start failures and timeouts clear the checking state and surface an error in Settings.

Settings is registered as an internal app and opened by `DesktopScreen.openSettingsWindow()`. Its `SettingsWindow.qml` is a lightweight native window shell that loads the existing sections from `SettingsWindowContent.qml` through a `Loader`; section-content load errors are logged and leave the window available with an explanatory fallback. Both QML resources are embedded by `src/shell/shell.qrc`.

### Desktop Control Bar
DesktopScreen.qml owns a full-width bottom bar (BottomControlBar.qml) split into independently loaded LauncherSection.qml at left, RunningApplicationsSection.qml at center, and ControlBar.qml Status at right. Existing AppRegistry, window model, BatteryMonitor, NotificationManager, ControlCenterController, ShellController, Settings, and notification routes are reused. Status contains only Controls, battery ring, battery percentage/AC indicator, notifications, and date/time.

### Desktop Control Center
`DesktopScreen.qml` creates `ControlCenter.qml` with a lazy asynchronous `Loader` only while the panel is open. The panel follows the 279×454 px lower-right frame in the supplied Figma design, with 12 px rounded corners, two 117×100 px connectivity/media cards, a 4×3 quick-action grid, horizontal brightness and volume sliders, and footer actions. Colors, spacing, icon names, and dimensions come from `qml/theme/Theme.qml` and `qml/icons/IconRegistry.qml`; SVGs are embedded from the Phosphor core 2.1.1 Regular set under the existing MIT license.

The panel is split across `ControlCenterConnectivity.qml`, `ControlCenterMedia.qml`, and two asynchronous `ControlCenterSlider.qml` instances. Each module has a local, truthful unavailable fallback so one component load error does not prevent its siblings or DesktopScreen from rendering. Opening the panel starts no new timer or synchronous controller probe; it asks the existing asynchronous `WifiService` to refresh while the controller keeps its existing polling lifecycle. Icons use asynchronous cached `Image` loading and the panel adds no blur. This is component-level fault handling inside `os-shell`; it does not isolate a shell crash or blocked event loop. The shell uses direct EGLFS and has no independent window/composition host for a separate Control Center process. Process-level isolation would require a separately scoped compositor and IPC architecture.

Controls call existing services: shared `WifiService` for Wi-Fi, `ControlCenterController` for Bluetooth/airplane/display/power actions, `NotificationManager` for Do Not Disturb, and `AudioManager` for media and volume. The quick-action grid reuses verified Power Mode, Do Not Disturb, Night Light, Dark Mode, Screenshot, and Battery Saver actions; unsupported positions remain empty. Wi-Fi and radio actions stay unavailable when their required service or adapter is missing, and the panel explicitly reports a missing Wi-Fi adapter while leaving Ethernet connectivity unaffected. Hotspot is kept unavailable until the backend can verify its active AP mode; a detected Wi-Fi adapter alone does not establish hotspot support or state. Power Mode requires the writable `powerprofilesctl` interface; the read-only ACPI profile value is not presented as a controllable action. Night Light invokes the detected `sct`, `redshift`, or `gammastep` command and reports failed commands without changing its displayed state. Media playback is disabled without an active media service. The 4×3 grid does not imply that location, focus, or other unimplemented services exist. Quick Action editing is reported unavailable because the previous edit affordance only changed its own highlight and did not edit or persist a layout. Settings routes through the existing Wi-Fi Settings action.

The brightness and volume controls are horizontal and preview while dragging; they submit one backend update when released. Brightness, volume, Bluetooth, power controls and physical Wi-Fi behavior depend on target hardware/services and are not claimed as verified by an offscreen component test. Missing QML modules show local fallback content and log the failed module; the shell stays in the same process, with no process-level crash or hang isolation.

`qml/theme/Theme.qml` is the shared QML singleton for semantic colors, spacing, typography, dimensions, and effect tokens. Its naming groups are `Theme.colors.*`, `Theme.typography.*`, `Theme.spacing.*`, `Theme.dimensions.*`, and `Theme.effects.*`. The Control Center’s palette, geometry, and motion use these semantic tokens rather than local design values. Dark and light palettes are provided, the mode starts dark, and unsupported modes fall back to dark. `qml/icons/IconRegistry.qml` maps semantic names and Regular/Fill weights to embedded Phosphor SVGs. `PhosphorIcon.qml` shows a question-mark fallback if an asset fails. The embedded Phosphor core 2.1.1 assets include the upstream MIT license; `currentColor` is adjusted for palette contrast. QML `Image` uses the Qt SVG image format plugin, so the installer ensures the Ubuntu runtime package `libqt6svg6` is present. Existing applications can migrate incrementally; this task applies the foundation to the Control Center only.

Each section has an independent QML Loader; load errors are logged and that section shows an unavailable label while siblings continue. DesktopScreen.restartControlBarModule() reloads Status. All sections remain inside os-shell: this is component-level handling, not process isolation, and a Loader cannot contain a shell crash or blocked event loop.

The Settings launch regression introduced in commit `309b98b` was a QML parse error in the Update section: a `lineHeight` property was left outside its `Text` element and an extra closing brace followed it. The previous `DesktopScreen.openSettingsWindow()` path silently ignored any component status other than `Ready`, which concealed the parse failure and created no window. The current source removes the malformed tail, reports component/create errors, and logs the App Menu click, internal launch routing, component resolution, and window visibility. This source-level correction must be rebuilt and installed on the target before it can be considered runtime-verified.

---

## 3. Configuration File Reference

### `/etc/os/os.conf` ([config/os.conf](../config/os.conf))
```ini
os_name=Project OS
logo_path=/usr/share/os/assets/logo.png
boot_min_duration_ms=1500
pam_service=os-login
qt_platform=eglfs
eglfs_integration=eglfs_kms
display_width=1366
display_height=768
tty_device=/dev/tty1
drm_device=/dev/dri/card0
```

### `/etc/os/desktop.conf` ([config/desktop.conf](../config/desktop.conf))
```ini
wallpaper_path=/usr/share/os/assets/wallpaper.png
wallpaper_mode=fill
background_color=#0b0f17
```

### User Lock Screen Config (`~/.config/os/lockscreen.conf`, fallback `/etc/os/lockscreen.conf`)
Managed by `LockScreenSettings` (`wallpaper_path`, clock seconds, Island visibility, notification preview/privacy toggles, power controls toggle).

---

## 4. Systemd Service & PAM Integration

- **Systemd Unit**: `/etc/systemd/system/os-session.service` (generated from [os-session.service.in](../systemd/os-session.service.in)).
  - `ExecStart=@OS_SHELL_EXEC_PATH@` (`/usr/local/bin/os-shell`)
  - `Restart=always`, `RestartSec=2`, `User=root`, `Group=root`, `TTYPath=/dev/tty1`, `WantedBy=graphical.target`.
- **PAM Service**: `/etc/pam.d/os-login` ([config/pam/os-login](../config/pam/os-login)) using `pam_unix.so`, `pam_nologin.so`, `pam_limits.so`, `pam_env.so`, and optional `pam_systemd.so`. No GNOME keyring module is required.

---

## 5. Installed Filesystem Paths

| Path | Purpose |
| --- | --- |
| `/usr/local/bin/os-shell` | Main graphical shell (Supervisor, Greeter, Desktop) |
| `/usr/local/bin/os-boot-renderer` | Early-boot DRM/KMS renderer |
| `/usr/local/bin/os-display-probe` | Display & input diagnostic probe |
| `/usr/local/bin/os-apply-update` | Root OTA update, backup/rollback, and verification helper |
| `/usr/local/bin/os-update` | Regular-user local source preflight; delegates to `os-apply-update` |
| `/etc/os/os.conf`, `/etc/os/desktop.conf` | Core OS and desktop configuration |
| `/etc/os/last-user` | Last authenticated username for Login Screen prioritization |
| `/etc/pam.d/os-login` | PAM configuration |
| `/etc/systemd/system/os-session.service` | Display session systemd unit |
| `/etc/sudoers.d/os-update`, `/etc/sudoers.d/os-power` | Scoped `NOPASSWD` rules for `%sudo` |
| `/usr/share/os/assets/` | Default `logo.png`, `wallpaper.png`, `settings.png`, `files.png` |
| `/usr/share/applications/os-*.desktop` | Desktop entries for Files and Settings |
| `/var/cache/os-update/` | Cached source clone (`os-2/`) and pre-install backup (`backup/`) |
| `/var/lib/os-update/` | Update state (`installed-commit`, `pending-verification`, `last-completed`) |
| `/var/log/os-update.log` | Persistent OTA update log |
| `~/.local/share/os-biometrics/` | Protected `0600` face template (`.tmpl`), config (`.conf`), and activity log |

---

## 6. Build & External Dependencies

- **Build**: CMake `>= 3.22`, C++20 compiler, Ninja (recommended) or Make, `pkg-config`, `git`.
- **Libraries**: Qt 6 (`Core`, `Gui`, `Qml`, `Quick`, `Network`), `libdrm`, `libpam` (`security/pam_appl.h`).
- **Runtime**: `systemd`, `udev`, `sudo`, Mesa EGL/GBM, `libinput`, `plymouth` (optional fallback).

## Networking and Wi-Fi

The shell uses one `os::shell::WifiService` shared by Settings and Control Center. It invokes the Ubuntu `network-manager` package's `nmcli` client through `QProcess` with fixed argument lists; long-running probes and operations execute on QtConcurrent workers. NetworkManager owns scanning, association, and connection profiles. `systemd/os-session.service` wants and is ordered after `NetworkManager.service`. `scripts/install.sh` installs `network-manager` when missing and enables/starts the service. The installer does not disable `systemd-networkd` or rewrite Netplan configuration; hosts that assign a wireless interface to another manager must resolve that ownership in their network configuration.

QML reads backend properties and calls invokable operations. `WifiService` identifies NetworkManager wireless devices strictly by `TYPE=wifi` and supplements that list with `/sys/class/net/<interface>/wireless` for wireless interfaces not exposed by NetworkManager. Ethernet devices such as VirtualBox `enp0s3` are never classified as Wi-Fi. With multiple adapters, the selected NetworkManager adapter prefers one in the `connected` state; otherwise it uses the first Wi-Fi adapter. The backend requests scan results for that selected interface and gets the connected SSID from the in-use AP's `SSID` field, never from the connection profile name. If NetworkManager reports a connected interface but no active SSID is available, the UI reports the generic `Connected to Wi-Fi` status. The status distinguishes unavailable NetworkManager, no Wi-Fi adapter, radio disabled, scanning, networks available, disconnected, connecting, and connected states. Authentication errors are reported separately from D-Bus, service, and authorization failures. Scans, refreshes, and connection operations run on QtConcurrent workers, so `nmcli` waits do not block the UI thread. Probe results are generation-checked; a probe started before a connection/radio operation or a newer refresh is discarded and followed by the queued probe. A VirtualBox guest exposing only virtual Ethernet correctly reports no wireless adapter; this does not verify physical scanning or connection behavior.

For a new secured connection, the shell creates a transient NetworkManager profile (`connection add save no`) and activates it with the password supplied on stdin using `passwd-file /dev/stdin`. The shell does not place the password in process arguments, environment variables, logs, or a temporary file; the transient profile is not written to disk. Existing saved NetworkManager profiles remain managed by NetworkManager under their prior secret policy. NetworkManager and polkit authorize operations; the shell must not run as root to bypass those permissions.

Runtime requirements are Ubuntu/Debian's `network-manager` package (provides `nmcli` and `NetworkManager.service`), systemd, D-Bus, a user session authorized by NetworkManager policy, and hardware-specific kernel drivers/firmware.
