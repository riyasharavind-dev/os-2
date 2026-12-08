# Build, Installation, Boot-Test, and Recovery (Ubuntu Server 24.04.5 LTS)

## 1. Pull & Build

```bash
cd ~/os-2
git pull origin main
chmod +x scripts/build.sh scripts/install.sh scripts/uninstall.sh
./scripts/build.sh
```

## 2. Install & Enable Boot Integration

```bash
sudo ./scripts/install.sh
```

This installs:
- `/usr/local/bin/os-shell` and `/usr/local/bin/os-display-probe`
- `/etc/os/os.conf` and `/etc/os/desktop.conf`
- `/usr/share/os/assets/logo.png`, `wallpaper.png`, and `settings.png`
- `/etc/pam.d/os-login`
- `/etc/systemd/system/os-session.service`
- `/usr/share/plymouth/themes/os-minimal/` (pure black `#000000` + thin white loading bar) and `/etc/default/grub.d/90-os-boot.cfg` (`quiet splash loglevel=3`)

It preserves SSH (`ssh.service`) and VT2–VT6 (`getty@tty2..6`), enables `os-session.service`, and sets the default target to `graphical.target` (backing up the previous target to `/etc/os/.previous-default-target`).

## 3. Test Immediately & Verify Non-Root Desktop

Start the service without rebooting first:

```bash
sudo systemctl start os-session.service
```

Then from SSH (`ssh -p 2222 os@127.0.0.1`) or VT2 (`Ctrl+Alt+F2`), verify after logging in:

```bash
ps -eo pid,ppid,user,uid,args | grep os-shell
```

Expected output:
- Supervisor `os-shell` running as `root`
- Desktop `os-shell --desktop --user os` running as **`os` (non-root)**

Check logs if needed:

```bash
journalctl -u os-session.service -b --no-pager
```

## 4. Full Reboot Test

```bash
sudo reboot
```

Verify:
1. VM boots directly into our Boot Screen (no Ubuntu desktop/taskbar/DM).
2. Transitions to the Login Screen.
3. Invalid credentials are rejected with inline feedback.
4. Valid Linux credentials transition to the wallpaper-only Desktop running as the non-root user.

## 4b. Testing & Enabling the Independent Boot Graphics Renderer (`os-boot-renderer`)

1. Run the core unit test and standalone DRM/KMS test (while Plymouth remains as fallback):
   ```bash
   ctest --test-dir build --output-on-failure
   sudo systemctl stop os-session.service
   sudo /usr/local/bin/os-boot-renderer --test-seconds 4
   sudo systemctl start os-session.service
   ```
2. After verifying the pure black screen + thin white loading bar renders and hands back cleanly to `os-shell`, migrate early boot from Plymouth to `os-boot-renderer`:
   ```bash
   sudo ./scripts/enable-boot-renderer.sh
   sudo reboot
   ```
3. To revert to Plymouth fallback at any time:
   ```bash
   sudo ./scripts/disable-boot-renderer.sh
   ```

## 5. Uninstall & Recovery

### Normal Uninstall
From VT2 (`Ctrl+Alt+F2`) or SSH:

```bash
sudo ~/os-2/scripts/uninstall.sh
```

To also remove installed binaries, configs, and assets:

```bash
sudo ~/os-2/scripts/uninstall.sh --purge
```

### Emergency Boot Recovery (If VT1/Display Hangs)
1. **SSH Recovery**: Connect via `ssh -p 2222 os@127.0.0.1` and run `sudo ~/os-2/scripts/uninstall.sh`.
2. **VT2 Recovery**: Press `Right Ctrl + F2` (VirtualBox Host+F2) or `Ctrl+Alt+F2`, log in on TTY2, and run `sudo ~/os-2/scripts/uninstall.sh`.
3. **GRUB Single-Boot Override**: At the GRUB menu, press `e`, append `systemd.unit=multi-user.target` to the `linux` line, press `Ctrl+X` to boot to text console, then run `sudo ~/os-2/scripts/uninstall.sh`.
