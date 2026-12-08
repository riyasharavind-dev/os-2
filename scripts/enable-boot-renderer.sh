#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: Please run as root (e.g. sudo ./scripts/enable-boot-renderer.sh)." >&2
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! -x /usr/local/bin/os-boot-renderer ]]; then
    echo "Error: /usr/local/bin/os-boot-renderer not found. Build and install first." >&2
    exit 1
fi

echo "[1/4] Installing initramfs hook and early-boot script..."
install -m 0755 "${ROOT_DIR}/initramfs/hooks/os-boot-renderer" /etc/initramfs-tools/hooks/os-boot-renderer
install -m 0755 "${ROOT_DIR}/initramfs/scripts/init-top/os-boot-renderer" /etc/initramfs-tools/scripts/init-top/os-boot-renderer

echo "[2/4] Disabling Plymouth and slow wait-online services for faster boot..."
systemctl mask plymouth-start.service plymouth-quit.service plymouth-quit-wait.service systemd-networkd-wait-online.service >/dev/null 2>&1 || true

echo "[3/4] Updating GRUB kernel parameters (os_bootgfx=1, quiet, no splash)..."
mkdir -p /etc/default/grub.d
cat > /etc/default/grub.d/90-os-boot.cfg <<'EOF'
# Custom OS Boot Graphics Renderer configuration (managed by os-2)
GRUB_TIMEOUT_STYLE=hidden
GRUB_TIMEOUT=0
GRUB_TERMINAL_OUTPUT="gfxterm"
GRUB_CMDLINE_LINUX_DEFAULT="quiet os_bootgfx=1 loglevel=0 rd.systemd.show_status=false systemd.show_status=false rd.udev.log_level=0 vt.global_cursor_default=0"
EOF

echo "[4/4] Rebuilding GRUB and initramfs..."
update-grub
update-initramfs -u

echo "Custom OS Boot Graphics Renderer enabled for next boot."
echo "To revert to Plymouth fallback: sudo ${ROOT_DIR}/scripts/disable-boot-renderer.sh"
