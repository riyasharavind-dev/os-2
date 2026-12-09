# C. Design Specifications

This document captures the UI and interaction design of Project OS components alongside their current implementation status.

---

## 1. Boot Screen & Boot Graphics (`Implemented`)
- **Early Boot (`os-boot-renderer`)**: Pure `#000000` background with a centered minimal white progress track/fill bar (`src/bootgfx/core/BootRenderer.cpp`), avoiding console/cursor flashes via `KD_GRAPHICS` and `vt.global_cursor_default=0`.
- **Fallback (`os-minimal` Plymouth)**: Matches the pure black + minimal white bar aesthetic (`plymouth/os-minimal/`).
- **Shell Boot Screen (`qml/boot/BootScreen.qml`)**: Displays configured `os_name` and `logo_path` from `/etc/os/os.conf` for at least `boot_min_duration_ms` (default `1500` ms) before transitioning to `LoginScreen`.

## 2. Login Screen & Authentication Flow (`Implemented` — `Needs Verification` on latest build)
- **Account Discovery (`UserAccounts`)**: Automatically scans `/etc/passwd` (`uid >= 1000 && uid != 65534`, valid login shells), prioritizes `/etc/os/last-user`, and resolves avatars (`/var/lib/AccountsService/icons/<user>`, `~/.face`, `~/.face.icon`).
- **UI (`qml/login/LoginScreen.qml`)**: Displays the Lock Screen wallpaper (`LockScreenSettings` including last-user config fallback when running as greeter), top-center `#000000` Dynamic Island, large digital clock + date + weekday, auto-selected account avatar/monogram with **password-only** input, account-switcher pills, and bottom-left Notification drawer + Power menu (Sleep, Restart, Shut Down with confirmation).

## 3. Lock Screen (`Implemented` — `Needs Verification` on latest build)
- **Overlay (`qml/desktop/LockScreen.qml`)**: Hosted inside `DesktopScreen.qml` (`z: 990`) so open desktop windows and state remain intact across lock/unlock.
- **Components**:
  - Independent customizable wallpaper (`LockScreenSettings` → `~/.config/os/lockscreen.conf`).
  - Large digital clock (`clockTimeText`, optional seconds `clockTimeWithSecondsText`, date `clockDateText`, weekday `clockWeekdayText`).
  - User avatar/monogram, password-only unlock via `--auth-fd`, and Switch User picker.
  - Bottom-left Notification button + privacy-aware drawer and Power button (Sleep, Restart, Shut Down with confirmation dialog).

## 4. Desktop Environment & Unified Bottom Control Panel (`Implemented`)
- **Desktop (`qml/desktop/DesktopScreen.qml`)**: Aspect-fitted configurable wallpaper (`WallpaperManager`), desktop icons (`File Manager`, `Settings`), context menu (`ContextMenu.qml`), and window host.
- **Unified Bottom Control Panel (`qml/desktop/ControlBar.qml`)**: Edge-aligned bottom taskbar spanning the desktop width (`height: 44px`, zero bottom gap):
  - **Left**: Launcher button (`appMenuOpen` toggle) + divider + running/minimized application icons with active indicators.
  - **Right (Control Center)**: Wi-Fi, Settings/Controls, **Circular Battery Indicator** (ring arc + external percentage text from `BatteryMonitor`, handling charging/discharging/full/unavailable), Notification Center bell, and Date/Time. Search has been removed from the Control Center.

## 5. Full-Screen Launcher & Universal Search (`Implemented` / `Partially Implemented`)
- **Launcher (`qml/desktop/AppMenu.qml`)**: Full-screen translucent overlay driven dynamically by `AppRegistry` (`.desktop` discovery). Hides the Launcher icon while open, and includes User/Power controls.
- **Universal Search (`qml/components/SearchBar.qml`, `SearchService`)**:
  - Fixed top-left search bar inside the Launcher filtering `AppRegistry` entries by name, description, and categories (`Implemented`).
  - Modular `ISearchProvider` architecture for future Files and Settings search providers (`Planned`).

## 6. Dynamic Island & Notification Center (`Implemented`)
- **Dynamic Island (`qml/desktop/Island.qml`)**: Pure `#000000` rounded rectangle (`width: 136`, `height: 30`, `radius: 11` idle) mounted at `z: 995` in `DesktopScreen.qml` and `LoginScreen.qml` so it persists across Boot Login, Desktop, and Lock Screen.
  - **Charging Animation**: Triggered once per `BatteryMonitor::chargingStarted()` transition (`false -> true`), displaying `"Charging"` + `<percentage>%` + pulsing green lightning bolt inside the exact `136x30` Island boundaries without resizing or expanding, and stopping immediately on `chargingStopped()`.
  - **Notifications & Privacy**: Supports `lockedMode`, `hideSensitive`, and `showPreviews` privacy masking.
  - **Face Unlock**: During Lock Screen Face Unlock, smoothly morphs into a `#000000` rounded square (`radius: 26`) displaying scanning, liveness, success, failure, and camera-unavailable states plus a green camera-active indicator.
- **Notification Center (`qml/desktop/NotificationCenter.qml`, `NotificationManager`)**: Persistent notification history, unread count, mark-read, clear all, Do Not Disturb (`doNotDisturb` suppressing Island popups while preserving history), and action navigation (`settings`, `files`, `lockscreen`).
- **Control Center (`qml/desktop/ControlCenter.qml`, `ControlCenterController`)**:
  - **Visual Parity**: Shares the exact geometry (`width: 340`, `radius: 18`, `topMargin: 58`, `bottomMargin: 62`, `rightMargin: 16`), frosted glass gradient (`#99E4EFFB` → `#80D2E3F7`), borders, card surfaces (`#D4EDF5FE` → `#BFE0EEFC`, `radius: 15`), typography, and `OutCubic` slide/fade animations as `NotificationCenter.qml`. Opens from `ControlBar`'s Controls/Wi-Fi icons and closes on outside click or `Escape` without opening Settings automatically.
  - **Real System Integration**: `ControlCenterController` probes and controls real Linux interfaces via `QProcess` (fixed executable/argument lists, never shell commands from QML) and `sysfs`: `nmcli` (Wi-Fi networks, Hotspot, VPN, Airplane Mode), `bluetoothctl` + `/sys/class/bluetooth` (Bluetooth power & devices), `/sys/class/net` (Ethernet), `/sys/class/backlight` + `brightnessctl` (Brightness), `pactl`/`wpctl` (Volume, Mute, Mic Mute, Output/Input sinks), `playerctl` (MPRIS Media playback), `powerprofilesctl`/ACPI `platform_profile` (Power Mode & Battery Saver, paired with `BatteryMonitor`), `/sys/bus/iio/devices` (Auto Rotate), `gammastep`/`redshift`/`sct` (Night Light), `QScreen::grabWindow`/`grim` (Screenshot to `Pictures`), `wf-recorder`/`ffmpeg` (Screen Recording to `Videos`), `NotificationManager::setDoNotDisturb()`, and `ShellController::lockScreen()`.
  - **Honest Hardware Limitations & Customization**: Features lacking hardware or daemon support (e.g., Miracast/Cast, Nearby Sharing, `geoclue` Location, or VM environments without backlight/Wi-Fi/Bluetooth/camera/accelerometer) report as unavailable with an explicit feedback banner instead of faking success. Supports inline expandable sub-views (Wi-Fi, Bluetooth, Audio, Battery) and persistent **Edit Quick Actions** (add, remove, reorder, reset defaults stored via `QSettings` in `~/.config/os/control-center.conf`).

## 7. Window Management & Built-In Apps (`Implemented`)
- **Window Container (`qml/components/Screen.qml`)**: Windows 11-inspired reusable window chrome (`8px` corner radius, left-aligned icon & title, right-aligned rectangular Minimize / Maximize-Restore / red-hover Close caption buttons) with drag-to-move, edge/corner resize, and taskbar registration.
- **File Manager (`qml/apps/FilesWindow.qml`, `FilesController`, `FileIndexService`, `StorageMonitor`)**: Windows 11 File Explorer-inspired layout featuring command toolbar (`+ New`, Cut, Copy, Paste, Rename, Delete, Sort, View, More), navigation bar (Back, Forward, Up, editable Address bar + Refresh, reused `SearchBar` filtering current location), left navigation pane (Home, Desktop, Documents, Downloads, Pictures, Music, Videos, Trash, This PC), **This PC** view (`Folders (6)` + `Devices and drives`), and smart virtual category views backed by `FileIndexService` so a single physical file in Downloads appears in Videos/Music/Documents/Pictures without duplication.
- **Browser (`qml/apps/BrowserWindow.qml`, `qml/apps/WebEngineTabView.qml`, `BrowserController`)**: Multi-tab browser built on `Screen.qml` with per-tab `WebEngineView` instances sharing `WebEngineProfile::defaultProfile()` (and an `offTheRecord` profile for Private Browsing), Google default search (configurable for DuckDuckGo/Bing), URL vs search separation, loading progress & error pages, interactive website permission prompts, Clear History/Cookies/Cache settings, and centralized XDG `Downloads` integration with pause/resume/cancel and search-URL download guards. Uses `Qt6::WebEngineQuick` when `qt6-webengine-dev` and `qml6-module-qtwebengine` are installed (`OS_HAS_WEBENGINE=1`, auto-provisioned by `scripts/apply-update.sh`), and strictly gates the `Qt6::Network` `Links on Page` fallback to `!browserController.webEngineEnabled` so WebEngine is always the primary renderer when enabled.
- **Photos (`src/photos/`, `qml/apps/PhotosWindow.qml`, `os-photos`, `config/applications/os-photos.desktop`)**:
  - **Modular Architecture**: Independent `os_photos` static library (`PhotoDecoder`, `PhotoThumbnailProvider`, `PhotoIndexService`, `PhotosController`) + standalone `os-photos` binary, embedded into `os-shell` via `PhotosWindow.qml` (`Screen.qml`, light/dark theme compatible).
  - **Gallery Home & Discovery**: Background recursive indexing (`QtConcurrent` + `QFileSystemWatcher` + `~/.cache/os/photos/index.json`) across `Pictures`, `Downloads`, `Desktop`, `Documents`, and user-added custom folders (excluding hidden/system directories), grouped chronologically (`Today`, `Yesterday`, `MMMM yyyy`) newest-first with **Photos**, **Albums** (folder-based, zero duplication), **Recent**, **Favourites** (`QSettings` persisted), and search.
  - **Async Thumbnails & Format Support**: Non-blocking `QQuickAsyncImageProvider` (`image://photothumb/`) with bounded memory cache (`64 MB`) and disk PNG thumbnail cache. Queries `QImageReader::supportedImageFormats()` at runtime (`qt6-image-formats-plugins`, `Qt6::Svg`, plus optional system plugins for AVIF/HEIC/JXL/PSD/RAW) and reports unsupported formats honestly.
  - **Full Image Viewer & OS Integration**: Zoom, mouse-wheel zoom, pan, fit-to-screen, actual size (`1:1`), rotate left/right, previous/next, fullscreen, slideshow, animated GIF playback, drag-and-drop, keyboard shortcuts, rename/copy/delete with confirmation, metadata inspector, **Set as Desktop Wallpaper** (`ShellController::setDesktopWallpaper` + `WallpaperManager`), and default image file association from `FilesController::openFile()`.
- **Settings (`qml/apps/SettingsWindow.qml`)**: Sidebar sections including Desktop Wallpaper, **Lock Screen** (independent wallpaper picker/preview/apply/restore + clock/Island/notification/power toggles), **Security & Privacy** (Authentication Methods, Face Recognition setup/removal, Login Protection, Camera & Privacy, Security Activity), and **System Update** (status phases, progress bar, error/log display, automatic reboot).
