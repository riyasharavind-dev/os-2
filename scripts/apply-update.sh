#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: os-apply-update must run as root." >&2
    exit 1
fi

REPO_URL="https://github.com/riyasharavind-dev/os-2.git"
CACHE_DIR="/var/cache/os-update"
SRC_DIR="${CACHE_DIR}/os-2"

echo "[STAGE:15] Downloading latest OS source from GitHub..."
mkdir -p "${CACHE_DIR}"
if [[ ! -d "${SRC_DIR}/.git" ]]; then
    rm -rf "${SRC_DIR}"
    git clone --branch main --single-branch "${REPO_URL}" "${SRC_DIR}"
else
    git -C "${SRC_DIR}" checkout -- scripts/*.sh 2>/dev/null || true
    git -C "${SRC_DIR}" fetch origin main
    git -C "${SRC_DIR}" reset --hard origin/main
fi
chmod +x "${SRC_DIR}/scripts/"*.sh 2>/dev/null || true

echo "[STAGE:40] Building OS components..."
touch "${SRC_DIR}/src/shell/shell.qrc" "${SRC_DIR}/src/probe/probe.qrc"
cmake -S "${SRC_DIR}" -B "${SRC_DIR}/build" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "${SRC_DIR}/build" --parallel

if [[ ! -s "${SRC_DIR}/build/src/shell/os-shell" ]]; then
    echo "Error: Build verification failed; rolling back without modifying installed OS." >&2
    exit 1
fi

echo "[STAGE:80] Installing updated OS binaries and assets..."
if [[ -e /usr/share/plymouth/themes/os-minimal ]] && [[ ! -d /usr/share/plymouth/themes/os-minimal ]]; then
    rm -f /usr/share/plymouth/themes/os-minimal
fi
mkdir -p /usr/share/plymouth/themes/os-minimal
cmake --install "${SRC_DIR}/build"
sync

POWER_SUDOERS="/etc/sudoers.d/os-power"
printf '%%sudo ALL=(root) NOPASSWD: /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff, /usr/bin/systemctl suspend, /bin/systemctl reboot, /bin/systemctl poweroff, /bin/systemctl suspend\n' > "${POWER_SUDOERS}"
chmod 0440 "${POWER_SUDOERS}"

if ! head -c 4 /usr/local/bin/os-shell | grep -q $'\x7fELF'; then
    echo "Error: Installed binary verification failed." >&2
    exit 1
fi

echo "[STAGE:95] Restarting OS graphical shell..."
systemctl daemon-reload
systemctl restart os-session.service
echo "[STAGE:100] Update complete."
