# K. End-User Guide

Welcome to **Project OS**. This guide covers everyday usage of the operating system.

---

## 1. Starting Up & Logging In
1. After power-on, the boot screen appears briefly and transitions to the **Login Screen**.
2. Your most recently used local account is selected automatically.
3. Enter your **password** and press **Enter** to unlock your desktop.
4. If multiple accounts exist on the computer, click **Switch User** (or select another account pill) before entering your password.

---

## 2. Desktop, Control Panel & Launcher
- **Unified Bottom Control Panel**: Runs permanently along the bottom edge of the screen. The left side holds the **Launcher** button and icons for currently open or minimized applications; the right side holds Wi-Fi, Controls, **Circular Battery Indicator** (ring + percentage), Notifications, and Date/Time.
- **Full-Screen App Launcher**: Click the Launcher button at the bottom-left to view all installed apps (including **File Manager** and **Settings**). Use the **Search** bar in the top-left corner to filter apps by name or category.
- **File Manager**: Browse Home, Desktop, Documents, Downloads, Pictures, Music, Videos, **Trash**, and **This PC**. Downloaded files are stored once in **Downloads** and automatically appear in Videos, Music, Documents, or Pictures without taking extra disk space.
- **Browser**: Multi-tab web browser with address/search bar, Back/Forward/Reload/Home, and a Downloads drawer that saves files directly to your centralized Downloads folder.

---

## 3. Lock Screen & Security
- Open the **User Menu** in the top bar and choose **Lock Screen** to lock your session while keeping open apps intact.
- On the Lock Screen:
  - Enter your password to return to your desktop, or choose **Switch User**.
  - Use the bottom-left **Notifications** button to view notifications (if enabled in Settings). Titles and message text are hidden when **Hide Sensitive Notification Content** is enabled or notification previews are disabled.
  - Use the bottom-left **Power** button for **Sleep**, **Restart**, or **Shut Down** (with confirmation).
  - The optional charging indicator is shown only when battery telemetry is available and displays the actual battery state.
  - The Control Center icon can be hidden independently of locked access. Locked access is disabled by default; when enabled, the lock screen exposes only volume and available brightness controls.

---

## 4. Settings & Customization
Open **Settings** from the Desktop or Launcher:
- **Wallpaper**: Choose or customize your Desktop wallpaper.
- **Lock Screen**: Choose an independent wallpaper, preview it and clock changes, then use **Apply** or **Cancel**. Configure clock style, position, font family, size, date/time format and seconds; notification privacy/layout; Control Center visibility/access; and charging indicator visibility/position. **Restore Default** selects the built-in wallpaper. Leaving the page cancels unapplied edits.
- **Depth Effect**: The optional setting is shown in Lock Screen customization, but semantic subject segmentation is unavailable in this build. The original wallpaper remains visible and the UI reports the fallback rather than fabricating a foreground cutout.
- **System Update**: Check for updates, install updates, and view build/commit status.

---

## 5. System Updates
1. When an update is available, you will receive a notification or see **Update Available** in **Settings → System Update**.
2. Click **Download & Install**. The OS downloads, verifies, tests, and installs the update safely.
3. If the update requires a restart, the screen shows **Restart required**. Choose **Restart Now** when you are ready; the OS does not restart automatically.
4. After logging back in, a notification confirms **OS Update Completed**.
5. If an update fails, your previous OS is preserved and an error message points to `/var/log/os-update.log`.

Developers can run `os-update` from a clean source checkout in the Ubuntu VM. It refuses to fetch or update a checkout with local changes and uses the same verified update service as Settings.

---

## 6. Restart, Shut Down & Troubleshooting
- **Restart / Shut Down**: Available from the **User Menu** (top bar), **App Launcher**, or **Lock Screen** power button.
- **Troubleshooting**: If the screen ever becomes unresponsive, switch to text console (`Ctrl+Alt+F2`) or connect via SSH to inspect logs (`journalctl -u os-session.service -b` or `/var/log/os-update.log`).
