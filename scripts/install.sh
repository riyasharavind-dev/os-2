#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: Please run as root (e.g. sudo ./scripts/install.sh)." >&2
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build"

if [[ ! -x "${BUILD_DIR}/src/shell/os-shell" ]] || [[ ! -s "${BUILD_DIR}/src/shell/os-shell" ]]; then
    echo "Error: Build artifacts not found or empty in ${BUILD_DIR}." >&2
    echo "Run ./scripts/build.sh first as your regular user." >&2
    exit 1
fi

echo "[0/5] Ensuring networking and Qt SVG support are installed..."
if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg-query >/dev/null 2>&1; then
    echo "Error: NetworkManager provisioning requires apt-get and dpkg-query on Ubuntu/Debian." >&2
    exit 1
fi
if ! dpkg-query -W -f='${Status}' network-manager 2>/dev/null | grep -q "install ok installed"; then
    DEBIAN_FRONTEND=noninteractive apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y network-manager
fi
systemctl enable --now NetworkManager.service

if ! dpkg-query -W -f='${Status}' libqt6svg6 2>/dev/null | grep -q "install ok installed"; then
    DEBIAN_FRONTEND=noninteractive apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y libqt6svg6
fi

echo "[1/5] Stopping active os-session.service (if running) and installing..."
systemctl stop os-session.service 2>/dev/null || true
if [[ -e /usr/share/plymouth/themes/os-minimal ]] && [[ ! -d /usr/share/plymouth/themes/os-minimal ]]; then
    rm -f /usr/share/plymouth/themes/os-minimal
fi
mkdir -p /usr/share/plymouth/themes/os-minimal
cmake --install "${BUILD_DIR}"
install -m 0755 "${ROOT_DIR}/scripts/apply-update.sh" /usr/local/bin/os-apply-update
sync

echo "[2/5] Verifying installed files..."
REQUIRED_FILES=(
    "/usr/local/bin/os-shell"
    "/usr/local/bin/os-apply-update"
    "/usr/local/bin/os-update"
    "/etc/os/os.conf"
    "/etc/os/desktop.conf"
    "/usr/share/os/assets/logo.png"
    "/usr/share/os/assets/wallpaper.png"
    "/etc/pam.d/os-login"
    "/etc/systemd/system/os-session.service"
)

for f in "${REQUIRED_FILES[@]}"; do
    if [[ ! -s "${f}" ]]; then
        echo "Error: Expected installed file missing or empty: ${f}" >&2
        exit 1
    fi
done

if ! head -c 4 /usr/local/bin/os-shell | grep -q $'\x7fELF'; then
    echo "Error: /usr/local/bin/os-shell is not a valid ELF executable." >&2
    exit 1
fi

chmod 0755 /usr/local/bin/os-shell
chmod 0755 /usr/local/bin/os-update
if [[ -f /usr/local/bin/os-apply-update ]]; then
    chmod 0755 /usr/local/bin/os-apply-update
    SUDOERS_FILE="/etc/sudoers.d/os-update"
    printf '%%sudo ALL=(root) NOPASSWD: /usr/local/bin/os-apply-update\n' > "${SUDOERS_FILE}"
    chmod 0440 "${SUDOERS_FILE}"
    if command -v visudo >/dev/null 2>&1; then
        visudo -cf "${SUDOERS_FILE}" >/dev/null
    fi
fi
POWER_SUDOERS="/etc/sudoers.d/os-power"
printf '%%sudo ALL=(root) NOPASSWD: /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff, /usr/bin/systemctl suspend, /bin/systemctl reboot, /bin/systemctl poweroff, /bin/systemctl suspend\n' > "${POWER_SUDOERS}"
chmod 0440 "${POWER_SUDOERS}"
if command -v visudo >/dev/null 2>&1; then
    visudo -cf "${POWER_SUDOERS}" >/dev/null
fi
chmod 0644 /etc/os/os.conf /etc/os/desktop.conf /etc/pam.d/os-login /etc/systemd/system/os-session.service

mkdir -p /var/lib/os-update
touch /var/log/os-update.log
if command -v git >/dev/null 2>&1 && git -C "${ROOT_DIR}" rev-parse --verify HEAD >/dev/null 2>&1; then
    git -C "${ROOT_DIR}" rev-parse HEAD > /var/lib/os-update/installed-commit
fi

echo "[3/5] Preserving existing default target and SSH access..."
TARGET_BACKUP="/etc/os/.previous-default-target"
if [[ ! -f "${TARGET_BACKUP}" ]]; then
    systemctl get-default > "${TARGET_BACKUP}"
fi

if systemctl is-enabled ssh.service >/dev/null 2>&1 || systemctl is-enabled sshd.service >/dev/null 2>&1; then
    echo "  SSH service detected and preserved."
else
    echo "  Note: SSH service is not enabled; VT2 (Ctrl+Alt+F2) remains available for recovery."
fi

echo "[4/5] Reloading systemd and enabling boot integration..."
systemctl daemon-reload
systemd-analyze verify /etc/systemd/system/os-session.service || true
systemctl enable os-session.service
systemctl set-default graphical.target

if [[ "${1:-}" != "--skip-splash" ]] && [[ -f "${ROOT_DIR}/scripts/setup-boot-splash.sh" ]]; then
    echo "[4b/5] Configuring minimal Plymouth boot splash..."
    bash "${ROOT_DIR}/scripts/setup-boot-splash.sh"
fi

echo "[5/5] Installation complete."
echo ""
echo "Verified:"
echo "  - Binary:   /usr/local/bin/os-shell"
echo "  - Configs:  /etc/os/os.conf, /etc/os/desktop.conf"
echo "  - Assets:   /usr/share/os/assets/logo.png, wallpaper.png"
echo "  - PAM:      /etc/pam.d/os-login"
echo "  - Systemd:  os-session.service enabled (default target: graphical.target)"
echo ""
echo "Next steps:"
echo "  1. Test immediately without rebooting: sudo systemctl start os-session.service"
echo "  2. Test full boot-to-login flow:      sudo reboot"
echo "  3. Recovery if needed:                Switch to VT2 (Ctrl+Alt+F2) or SSH and run:"
echo "                                        sudo ${ROOT_DIR}/scripts/uninstall.sh"
