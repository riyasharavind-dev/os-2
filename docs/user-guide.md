# K. End-User Guide

Welcome to **Project OS**. This guide covers everyday usage of the operating system.

---

## 1. Starting Up & Logging In
1. After power-on, the boot screen appears briefly and transitions to the **Login Screen**.
2. Your most recently used local account is selected automatically.
3. Enter your **password** and press **Enter** to unlock your desktop.
4. If multiple accounts exist on the computer, click **Switch User** (or select another account pill) before entering your password.

---

## 2. Desktop, Control Bars & Launcher
- **Top Control Bar**: Displays system status (network/Wi-Fi, volume, battery if present, Notification Center bell, date/time, and the **User Menu**).
- **Bottom Control Bar**: Contains the **Launcher** button on the left and icons for currently open or minimized applications. Click a running app icon to focus or restore its window.
- **Full-Screen App Launcher**: Click the Launcher button to view all installed apps (including **File Manager** and **Settings**). Use the **Search** bar in the top-left corner to filter apps by name or category.
- **File Manager**: Browse Home, Desktop, Documents, Downloads, Pictures, Music, Videos, **Trash**, and **Storage / Devices**. Supports Back/Forward/Up navigation, editable address bar, search, Grid/List view, sorting, multi-select (`Ctrl`/`Shift`), drag-and-drop, right-click actions (New Folder, Rename, Copy/Cut/Paste, Move, Trash/Restore, Properties, Open With), and Safe Eject for USB drives.

---

## 3. Lock Screen & Security
- Open the **User Menu** in the top bar and choose **Lock Screen** to lock your session while keeping open apps intact.
- On the Lock Screen:
  - Enter your password to return to your desktop, or choose **Switch User**.
  - Use the bottom-left **Notifications** button to view notifications (if enabled in Settings).
  - Use the bottom-left **Power** button for **Sleep**, **Restart**, or **Shut Down** (with confirmation).

---

## 4. Settings & Customization
Open **Settings** from the Desktop or Launcher:
- **Wallpaper**: Choose or customize your Desktop wallpaper.
- **Lock Screen**: Choose an independent Lock Screen wallpaper, preview changes, click **Apply** or **Restore Default**, and toggle clock seconds, Dynamic Island, notification previews, or Lock Screen power controls.
- **System Update**: Check for updates, install updates, and view build/commit status.

---

## 5. System Updates
1. When an update is available, you will receive a notification or see **Update Available** in **Settings → System Update**.
2. Click **Download & Update**. The OS downloads, verifies, and installs the update safely.
3. If the update requires a restart, the screen shows **Restart required** → **Restarting...** and automatically reboots into the updated OS.
4. After logging back in, a notification confirms **OS Update Completed**.
5. If an update fails, your previous OS is preserved and an error message points to `/var/log/os-update.log`.

---

## 6. Restart, Shut Down & Troubleshooting
- **Restart / Shut Down**: Available from the **User Menu** (top bar), **App Launcher**, or **Lock Screen** power button.
- **Troubleshooting**: If the screen ever becomes unresponsive, switch to text console (`Ctrl+Alt+F2`) or connect via SSH to inspect logs (`journalctl -u os-session.service -b` or `/var/log/os-update.log`).
