#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: Please run as root (e.g. sudo ./scripts/disable-boot-renderer.sh)." >&2
    exit 1
fi

echo "[1/3] Removing os-boot-renderer initramfs hooks..."
rm -f /etc/initramfs-tools/hooks/os-boot-renderer
rm -f /etc/initramfs-tools/scripts/init-top/os-boot-renderer

echo "[2/3] Re-enabling Plymouth fallback..."
systemctl unmask plymouth-start.service plymouth-quit.service plymouth-quit-wait.service systemd-networkd-wait-online.service >/dev/null 2>&1 || true

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "${ROOT_DIR}/scripts/setup-boot-splash.sh" ]]; then
    bash "${ROOT_DIR}/scripts/setup-boot-splash.sh"
else
    update-grub
    update-initramfs -u
fi

echo "[3/3] Reverted to Plymouth fallback."
