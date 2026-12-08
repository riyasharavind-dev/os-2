#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: Please run as root (e.g. sudo ./scripts/setup-boot-splash.sh)." >&2
    exit 1
fi

THEME_DIR="/usr/share/plymouth/themes/os-minimal"
THEME_FILE="${THEME_DIR}/os-minimal.plymouth"
GRUB_DROPIN="/etc/default/grub.d/90-os-boot.cfg"
INITRAMFS_MODULES="/etc/initramfs-tools/modules"

echo "[1/6] Checking Plymouth installation..."
if ! command -v plymouth >/dev/null 2>&1 || [[ ! -f /usr/lib/x86_64-linux-gnu/plymouth/script.so ]]; then
    echo "  Installing plymouth and plymouth-themes..."
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y plymouth plymouth-themes
fi

if [[ ! -f "${THEME_FILE}" ]]; then
    echo "Error: Plymouth theme not found at ${THEME_FILE}. Run cmake --install build first." >&2
    exit 1
fi

echo "[2/6] Activating os-minimal Plymouth theme..."
update-alternatives --install \
    /usr/share/plymouth/themes/default.plymouth \
    default.plymouth \
    "${THEME_FILE}" \
    200
update-alternatives --set default.plymouth "${THEME_FILE}"

mkdir -p /etc/plymouth
cat > /etc/plymouth/plymouthd.conf <<'EOF'
[Daemon]
Theme=os-minimal
ShowDelay=0
DeviceTimeout=8
EOF

echo "[3/6] Ensuring early DRM/KMS (vmwgfx) in initramfs..."
if [[ -f "${INITRAMFS_MODULES}" ]]; then
    if ! grep -qx "vmwgfx" "${INITRAMFS_MODULES}"; then
        echo "vmwgfx" >> "${INITRAMFS_MODULES}"
    fi
fi

echo "[4/6] Preventing premature plymouth-quit before os-session..."
systemctl mask plymouth-quit.service plymouth-quit-wait.service >/dev/null 2>&1 || true

echo "[5/6] Configuring quiet/splash kernel parameters via ${GRUB_DROPIN}..."
mkdir -p /etc/default/grub.d
cat > "${GRUB_DROPIN}" <<'EOF'
# Custom OS minimal boot splash configuration (managed by os-2)
GRUB_TIMEOUT_STYLE=hidden
GRUB_TIMEOUT=1
GRUB_TERMINAL_OUTPUT="gfxterm"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash loglevel=0 rd.systemd.show_status=false systemd.show_status=false rd.udev.log_level=0 vt.global_cursor_default=0"
EOF

echo "[6/6] Updating GRUB and initramfs..."
update-grub
update-initramfs -u

echo "Boot splash setup complete."
