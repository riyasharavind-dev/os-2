# Quick Start: Build, Install, Boot-Test & Recovery

> This quick-start guide is preserved for convenience. For full details, see the **[Developer Guide](developer-guide.md)**, **[System Operations](operations.md)**, and **[Testing & QA](testing.md)**.

## 1. Pull, Build, Test & Install (Ubuntu Server 24.04.5 LTS)

```bash
cd ~/os-2
git pull origin main
./scripts/verify-release.sh --clean   # or ./scripts/build.sh
sudo ./scripts/install.sh
sudo systemctl restart os-session.service
```

## 2. Verify Process Separation

```bash
ps -eo pid,ppid,user,uid,args | grep os-shell
journalctl -u os-session.service -b --no-pager
```

Expected: `os-shell` supervisor running as `root`, and `os-shell --desktop --user <name>` running as your non-root user.

## 3. Recovery (SSH, VT2, or GRUB)

- **SSH / VT2 (`Ctrl+Alt+F2`)**: `sudo ~/os-2/scripts/uninstall.sh`
- **GRUB**: Press `e`, append `systemd.unit=multi-user.target` to the `linux` line, boot with `Ctrl+X`, and run `uninstall.sh`.
