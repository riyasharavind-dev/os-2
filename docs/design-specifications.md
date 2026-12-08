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
- **Notification Center (`qml/desktop/NotificationCenter.qml`, `NotificationManager`)**: Persistent notification history, unread count, mark-read, clear all, and action navigation (`settings`, `files`, `lockscreen`).

## 7. Window Management & Built-In Apps (`Implemented`)
- **Window Container (`qml/components/Screen.qml`)**: Reusable draggable/resizable window chrome with title bar, minimize/maximize/close controls, and taskbar registration.
- **File Manager (`qml/apps/FilesWindow.qml`, `FilesController`, `StorageMonitor`)**: Renamed from *Files* to **File Manager**. Features left sidebar (Home, Desktop, Documents, Downloads, Pictures, Music, Videos, Trash, Storage / Devices), top navigation bar (Back, Forward, Up, editable Address bar, Search, Grid/List view switch, Sort options), folder & file-type icons, multi-file selection, drag-and-drop moves, right-click context menu, file operations (New Folder, Rename, Copy/Cut/Paste, Move, Trash/Restore, Properties, Open With), and Storage view with internal/partition/USB capacity bars and Safe Eject.
- **Settings (`qml/apps/SettingsWindow.qml`)**: Sidebar sections including Desktop Wallpaper, **Lock Screen** (independent wallpaper picker/preview/apply/restore + clock/Island/notification/power toggles), **Security & Privacy** (Authentication Methods, Face Recognition setup/removal, Login Protection, Camera & Privacy, Security Activity), and **System Update** (status phases, progress bar, error/log display, automatic reboot).
