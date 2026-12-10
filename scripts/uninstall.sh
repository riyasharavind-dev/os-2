#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: Please run as root (e.g. sudo ./scripts/uninstall.sh)." >&2
    exit 1
fi

PURGE=false
if [[ "${1:-}" == "--purge" ]]; then
    PURGE=true
fi

echo "[1/4] Stopping and disabling os-session.service..."
systemctl stop os-session.service 2>/dev/null || true
systemctl disable os-session.service 2>/dev/null || true

echo "[2/4] Restoring VT1 getty and previous systemd default target..."
systemctl enable getty@tty1.service 2>/dev/null || true

PREV_TARGET="multi-user.target"
TARGET_BACKUP="/etc/os/.previous-default-target"
if [[ -f "${TARGET_BACKUP}" ]]; then
    READ_TARGET="$(tr -d '[:space:]' < "${TARGET_BACKUP}")"
    if [[ -n "${READ_TARGET}" ]]; then
        PREV_TARGET="${READ_TARGET}"
    fi
fi
systemctl set-default "${PREV_TARGET}"

if [[ "${PURGE}" == "true" ]]; then
    echo "[3/4] Removing installed OS shell files (--purge)..."
    rm -f /usr/local/bin/os-shell /usr/local/bin/os-display-probe /usr/local/bin/os-apply-update /usr/local/bin/os-update /usr/local/bin/os-boot-renderer
    rm -f /etc/initramfs-tools/hooks/os-boot-renderer /etc/initramfs-tools/scripts/init-top/os-boot-renderer
    rm -f /etc/sudoers.d/os-update /etc/sudoers.d/os-power
    rm -f /etc/systemd/system/os-session.service
    rm -f /etc/pam.d/os-login
    rm -rf /etc/os /usr/share/os
    update-alternatives --remove default.plymouth /usr/share/plymouth/themes/os-minimal/os-minimal.plymouth 2>/dev/null || true
    rm -rf /usr/share/plymouth/themes/os-minimal
else
    echo "[3/4] Keeping installed files (pass --purge to remove binaries/configs)."
fi

if [[ -f /etc/default/grub.d/90-os-boot.cfg ]]; then
    echo "[3b/4] Restoring default GRUB and Plymouth boot settings..."
    rm -f /etc/default/grub.d/90-os-boot.cfg
    rm -f /etc/plymouth/plymouthd.conf
    systemctl unmask plymouth-quit.service plymouth-quit-wait.service 2>/dev/null || true
    update-alternatives --auto default.plymouth 2>/dev/null || true
    update-grub 2>/dev/null || true
    update-initramfs -u 2>/dev/null || true
fi

echo "[4/4] Reloading systemd..."
systemctl daemon-reload
systemctl start getty@tty1.service 2>/dev/null || true

echo ""
echo "Recovery complete. Default target restored to: ${PREV_TARGET}"
