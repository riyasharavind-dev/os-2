#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: os-apply-update must run as root." >&2
    exit 1
fi

REPO_URL="${OS_UPDATE_REPO_URL:-https://github.com/riyasharavind-dev/os-2.git}"
CACHE_DIR="${OS_UPDATE_CACHE_DIR:-/var/cache/os-update}"
SRC_DIR="${CACHE_DIR}/os-2"
BACKUP_DIR="${CACHE_DIR}/backup"
STATE_DIR="${OS_UPDATE_STATE_DIR:-/var/lib/os-update}"
LOG_FILE="${OS_UPDATE_LOG_FILE:-/var/log/os-update.log}"
LOCK_FILE="${OS_UPDATE_LOCK_FILE:-/run/os-update.lock}"
INSTALL_PREFIX="${OS_UPDATE_INSTALL_PREFIX:-/usr/local}"
DRY_RUN="${OS_UPDATE_DRY_RUN:-0}"

mkdir -p "$(dirname "${LOG_FILE}")" "${CACHE_DIR}" "${STATE_DIR}" "$(dirname "${LOCK_FILE}")"
exec > >(tee -a "${LOG_FILE}") 2>&1

echo "============================================================"
echo "[OS-UPDATE] Started at $(date -Is)"
echo "============================================================"

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
    echo "Error: Another OS update is already in progress." >&2
    exit 1
fi

INSTALL_ACTIVE=0
BACKUP_READY=0

rollback_on_error() {
    local exit_code=$?
    if [[ ${INSTALL_ACTIVE} -eq 1 && ${BACKUP_READY} -eq 1 && -d "${BACKUP_DIR}" ]]; then
        echo "[OS-UPDATE] Installation failed (exit ${exit_code}); restoring previous OS files from backup..." >&2
        if [[ -d "${BACKUP_DIR}/bin" ]]; then
            cp -a "${BACKUP_DIR}/bin/." "${INSTALL_PREFIX}/bin/" || true
        fi
        if [[ -d "${BACKUP_DIR}/etc_os" ]]; then
            mkdir -p /etc/os
            cp -a "${BACKUP_DIR}/etc_os/." /etc/os/ || true
        fi
        if [[ -f "${BACKUP_DIR}/os-session.service" ]]; then
            cp -a "${BACKUP_DIR}/os-session.service" /etc/systemd/system/os-session.service || true
        fi
        if [[ -f "${BACKUP_DIR}/os-login" ]]; then
            cp -a "${BACKUP_DIR}/os-login" /etc/pam.d/os-login || true
        fi
        if [[ -d "${BACKUP_DIR}/assets" ]]; then
            mkdir -p /usr/share/os/assets
            cp -a "${BACKUP_DIR}/assets/." /usr/share/os/assets/ || true
        fi
        if [[ -d "${BACKUP_DIR}/plymouth" ]]; then
            mkdir -p /usr/share/plymouth/themes/os-minimal
            cp -a "${BACKUP_DIR}/plymouth/." /usr/share/plymouth/themes/os-minimal/ || true
        fi
        systemctl daemon-reload 2>/dev/null || true
        sync
        echo "[OS-UPDATE] Rollback to previous OS files completed. Logs preserved at ${LOG_FILE}." >&2
    else
        echo "[OS-UPDATE] Update aborted before system installation (exit ${exit_code}). Running OS was not modified. Logs: ${LOG_FILE}" >&2
    fi
    exit "${exit_code}"
}
trap rollback_on_error ERR

record_previous_commit() {
    if [[ -f "${STATE_DIR}/installed-commit" ]]; then
        tr -d '[:space:]' < "${STATE_DIR}/installed-commit"
    elif [[ -d "${SRC_DIR}/.git" ]]; then
        git -C "${SRC_DIR}" rev-parse HEAD 2>/dev/null || true
    fi
}

OLD_COMMIT="$(record_previous_commit)"

echo "[STAGE:15] Downloading update..."
if [[ ! -d "${SRC_DIR}/.git" ]]; then
    rm -rf "${SRC_DIR}"
    git clone --branch main --single-branch "${REPO_URL}" "${SRC_DIR}"
else
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" checkout -- scripts/*.sh 2>/dev/null || true
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" fetch origin main
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" reset --hard origin/main
fi
chmod +x "${SRC_DIR}/scripts/"*.sh 2>/dev/null || true

echo "[STAGE:35] Verifying update package and compatibility..."
NEW_COMMIT="$(git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" rev-parse --verify HEAD)"
if [[ -z "${NEW_COMMIT}" ]]; then
    echo "Error: Unable to resolve downloaded commit SHA." >&2
    exit 1
fi

if [[ -n "${OS_UPDATE_EXPECTED_COMMIT:-}" ]] && [[ "${NEW_COMMIT}" != "${OS_UPDATE_EXPECTED_COMMIT}" ]]; then
    echo "Error: Downloaded commit (${NEW_COMMIT}) does not match expected commit (${OS_UPDATE_EXPECTED_COMMIT})." >&2
    exit 1
fi

git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" fsck --connectivity-only --no-progress

REQUIRED_SRC_FILES=(
    "${SRC_DIR}/CMakeLists.txt"
    "${SRC_DIR}/src/shell/main.cpp"
    "${SRC_DIR}/systemd/os-session.service.in"
    "${SRC_DIR}/scripts/install.sh"
    "${SRC_DIR}/config/pam/os-login"
)
for f in "${REQUIRED_SRC_FILES[@]}"; do
    if [[ ! -s "${f}" ]]; then
        echo "Error: Update package integrity check failed; missing ${f}." >&2
        exit 1
    fi
done

for tool in cmake git; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        echo "Error: Required compatibility dependency '${tool}' is not installed." >&2
        exit 1
    fi
done

GENERATOR_ARG=()
if command -v ninja >/dev/null 2>&1; then
    GENERATOR_ARG=(-G Ninja)
fi

echo "[STAGE:50] Building and verifying OS components..."
touch "${SRC_DIR}/src/shell/shell.qrc" "${SRC_DIR}/src/probe/probe.qrc"
if ! cmake -S "${SRC_DIR}" -B "${SRC_DIR}/build" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release; then
    echo "[OS-UPDATE] Retrying CMake configure with a clean build directory..."
    rm -rf "${SRC_DIR}/build"
    cmake -S "${SRC_DIR}" -B "${SRC_DIR}/build" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release
fi
cmake --build "${SRC_DIR}/build" --parallel

if command -v ctest >/dev/null 2>&1; then
    ctest --test-dir "${SRC_DIR}/build" --output-on-failure
fi

BUILT_BINS=(
    "${SRC_DIR}/build/src/shell/os-shell"
    "${SRC_DIR}/build/src/bootgfx/os-boot-renderer"
    "${SRC_DIR}/build/src/probe/os-display-probe"
)
for b in "${BUILT_BINS[@]}"; do
    if [[ ! -s "${b}" ]] || ! head -c 4 "${b}" | grep -q $'\x7fELF'; then
        echo "Error: Build verification failed for ${b}; working OS preserved." >&2
        exit 1
    fi
done

if [[ "${DRY_RUN}" == "1" ]]; then
    echo "[REBOOT_REQUIRED:0]"
    echo "[STAGE:100] Dry-run verification completed."
    exit 0
fi

echo "[STAGE:70] Backing up current OS installation..."
rm -rf "${BACKUP_DIR}"
mkdir -p "${BACKUP_DIR}/bin" "${BACKUP_DIR}/etc_os" "${BACKUP_DIR}/assets" "${BACKUP_DIR}/plymouth"
for bin_name in os-shell os-boot-renderer os-display-probe os-apply-update; do
    if [[ -f "${INSTALL_PREFIX}/bin/${bin_name}" ]]; then
        cp -a "${INSTALL_PREFIX}/bin/${bin_name}" "${BACKUP_DIR}/bin/"
    fi
done
if [[ -d /etc/os ]]; then
    cp -a /etc/os/. "${BACKUP_DIR}/etc_os/" || true
fi
if [[ -f /etc/systemd/system/os-session.service ]]; then
    cp -a /etc/systemd/system/os-session.service "${BACKUP_DIR}/os-session.service"
fi
if [[ -f /etc/pam.d/os-login ]]; then
    cp -a /etc/pam.d/os-login "${BACKUP_DIR}/os-login"
fi
if [[ -d /usr/share/os/assets ]]; then
    cp -a /usr/share/os/assets/. "${BACKUP_DIR}/assets/" || true
fi
if [[ -d /usr/share/plymouth/themes/os-minimal ]]; then
    cp -a /usr/share/plymouth/themes/os-minimal/. "${BACKUP_DIR}/plymouth/" || true
fi
BACKUP_READY=1

echo "[STAGE:80] Installing updated OS binaries and configuration..."
INSTALL_ACTIVE=1
if [[ -e /usr/share/plymouth/themes/os-minimal ]] && [[ ! -d /usr/share/plymouth/themes/os-minimal ]]; then
    rm -f /usr/share/plymouth/themes/os-minimal
fi
mkdir -p /usr/share/plymouth/themes/os-minimal
cmake --install "${SRC_DIR}/build" --prefix "${INSTALL_PREFIX}"
sync

INSTALLED_BINS=(
    "${INSTALL_PREFIX}/bin/os-shell"
    "${INSTALL_PREFIX}/bin/os-boot-renderer"
    "${INSTALL_PREFIX}/bin/os-display-probe"
)
for b in "${INSTALLED_BINS[@]}"; do
    if [[ ! -s "${b}" ]] || ! head -c 4 "${b}" | grep -q $'\x7fELF'; then
        echo "Error: Installed binary verification failed for ${b}." >&2
        exit 1
    fi
done

if [[ ! -s /etc/systemd/system/os-session.service ]] || [[ ! -s /etc/pam.d/os-login ]]; then
    echo "Error: Required systemd or PAM configuration missing after install." >&2
    exit 1
fi

chmod 0755 "${INSTALL_PREFIX}/bin/os-shell" "${INSTALL_PREFIX}/bin/os-boot-renderer" "${INSTALL_PREFIX}/bin/os-display-probe"
if [[ -f "${INSTALL_PREFIX}/bin/os-apply-update" ]]; then
    chmod 0755 "${INSTALL_PREFIX}/bin/os-apply-update"
fi

POWER_SUDOERS="/etc/sudoers.d/os-power"
printf '%%sudo ALL=(root) NOPASSWD: /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff, /usr/bin/systemctl suspend, /bin/systemctl reboot, /bin/systemctl poweroff, /bin/systemctl suspend\n' > "${POWER_SUDOERS}"
chmod 0440 "${POWER_SUDOERS}"
if command -v visudo >/dev/null 2>&1; then
    visudo -cf "${POWER_SUDOERS}" >/dev/null
fi

UPDATE_SUDOERS="/etc/sudoers.d/os-update"
printf '%%sudo ALL=(root) NOPASSWD: /usr/local/bin/os-apply-update\n' > "${UPDATE_SUDOERS}"
chmod 0440 "${UPDATE_SUDOERS}"
if command -v visudo >/dev/null 2>&1; then
    visudo -cf "${UPDATE_SUDOERS}" >/dev/null
fi

systemctl daemon-reload
systemd-analyze verify /etc/systemd/system/os-session.service || true

if [[ -f /etc/initramfs-tools/hooks/os-boot-renderer ]] && [[ -f /etc/initramfs-tools/scripts/init-top/os-boot-renderer ]]; then
    install -m 0755 "${SRC_DIR}/initramfs/hooks/os-boot-renderer" /etc/initramfs-tools/hooks/os-boot-renderer
    install -m 0755 "${SRC_DIR}/initramfs/scripts/init-top/os-boot-renderer" /etc/initramfs-tools/scripts/init-top/os-boot-renderer
    if command -v update-initramfs >/dev/null 2>&1; then
        update-initramfs -u
    fi
fi

printf '%s\n' "${NEW_COMMIT}" > "${STATE_DIR}/installed-commit"
sync
INSTALL_ACTIVE=0

echo "[STAGE:90] Checking reboot requirement..."
REBOOT_REQUIRED=0
if [[ -f /run/reboot-required ]]; then
    REBOOT_REQUIRED=1
elif [[ -z "${OLD_COMMIT}" ]] || [[ "${OLD_COMMIT}" == "${NEW_COMMIT}" ]]; then
    REBOOT_REQUIRED=1
else
    CHANGED_FILES="$(git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" diff --name-only "${OLD_COMMIT}" "${NEW_COMMIT}" || true)"
    if echo "${CHANGED_FILES}" | grep -qE '^(src/|qml/|systemd/|initramfs/|plymouth/|config/|CMakeLists\.txt|scripts/(apply-update|install|setup-boot-splash|enable-boot-renderer)\.sh)'; then
        REBOOT_REQUIRED=1
    fi
fi

if [[ ${REBOOT_REQUIRED} -eq 1 ]]; then
    cat > "${STATE_DIR}/pending-verification" <<EOF
TARGET_COMMIT=${NEW_COMMIT}
PREVIOUS_COMMIT=${OLD_COMMIT}
TIMESTAMP=$(date -Is)
REBOOT_REQUIRED=1
LOG_FILE=${LOG_FILE}
EOF
    sync
    echo "[REBOOT_REQUIRED:1]"
    echo "[STAGE:95] Restart required. Ready to reboot."
else
    rm -f "${STATE_DIR}/pending-verification"
    cat > "${STATE_DIR}/last-completed" <<EOF
TARGET_COMMIT=${NEW_COMMIT}
PREVIOUS_COMMIT=${OLD_COMMIT}
TIMESTAMP=$(date -Is)
REBOOT_REQUIRED=0
LOG_FILE=${LOG_FILE}
EOF
    sync
    echo "[REBOOT_REQUIRED:0]"
    echo "[STAGE:100] Update completed."
fi

echo "[OS-UPDATE] Finished cleanly at $(date -Is) (reboot_required=${REBOOT_REQUIRED})"
