#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${OS_UPDATE_REPO_URL:-https://github.com/riyasharavind-dev/os-2.git}"
UPDATE_BRANCH="main"
CACHE_DIR="${OS_UPDATE_CACHE_DIR:-/var/cache/os-update}"
SRC_DIR="${CACHE_DIR}/os-2"
BACKUP_DIR="${CACHE_DIR}/backup"
STATE_DIR="${OS_UPDATE_STATE_DIR:-/var/lib/os-update}"
LOG_FILE="${OS_UPDATE_LOG_FILE:-/var/log/os-update.log}"
LOCK_FILE="${OS_UPDATE_LOCK_FILE:-/run/os-update.lock}"
INSTALL_PREFIX="${OS_UPDATE_INSTALL_PREFIX:-/usr/local}"
ETC_OS_DIR="${OS_UPDATE_ETC_OS_DIR:-/etc/os}"
SYSTEMD_DIR="${OS_UPDATE_SYSTEMD_DIR:-/etc/systemd/system}"
PAM_DIR="${OS_UPDATE_PAM_DIR:-/etc/pam.d}"
PLYMOUTH_DIR="${OS_UPDATE_PLYMOUTH_DIR:-/usr/share/plymouth/themes/os-minimal}"
ASSETS_DIR="${OS_UPDATE_ASSETS_DIR:-/usr/share/os/assets}"
APPS_DIR="${OS_UPDATE_APPS_DIR:-/usr/share/applications}"
DRY_RUN="${OS_UPDATE_DRY_RUN:-0}"
MIN_FREE_KB="${OS_UPDATE_MIN_FREE_KB:-262144}" # 256 MB
PACKAGE_FILE=""
MANIFEST_FILE=""
SIG_FILE=""
REQUIRE_SIGNATURE="${OS_UPDATE_REQUIRE_SIGNATURE:-0}"
ALLOW_RECOVERY_DOWNGRADE=0
EXPECTED_COMMIT="${OS_UPDATE_EXPECTED_COMMIT:-}"
PRINT_CONFIG=0
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --package) [[ $# -ge 2 ]] || { echo "Missing value for --package." >&2; exit 2; }; PACKAGE_FILE="$2"; shift 2 ;;
        --manifest) [[ $# -ge 2 ]] || { echo "Missing value for --manifest." >&2; exit 2; }; MANIFEST_FILE="$2"; shift 2 ;;
        --sig) [[ $# -ge 2 ]] || { echo "Missing value for --sig." >&2; exit 2; }; SIG_FILE="$2"; shift 2 ;;
        --expected-commit) [[ $# -ge 2 ]] || { echo "Missing value for --expected-commit." >&2; exit 2; }; EXPECTED_COMMIT="$2"; shift 2 ;;
        --require-signature) REQUIRE_SIGNATURE=1; shift ;;
        --allow-recovery-downgrade) ALLOW_RECOVERY_DOWNGRADE=1; shift ;;
        --print-config) PRINT_CONFIG=1; shift ;;
        --source-build) shift ;; # explicit developer source build mode
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

if [[ "${PRINT_CONFIG}" -eq 1 ]]; then
    printf '%s\n%s\n' "${REPO_URL}" "${UPDATE_BRANCH}"
    exit 0
fi

if [[ "${EUID}" -ne 0 ]] && [[ "${OS_UPDATE_ALLOW_NONROOT:-0}" != "1" ]]; then
    echo "Error: os-apply-update must run as root." >&2
    exit 1
fi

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

SNAPSHOT_DIR="${STATE_DIR}/rollback-snapshot"
TX_FILE="${STATE_DIR}/update-transaction"
INSTALL_ACTIVE=0
BACKUP_READY=0

rollback_on_error() {
    local exit_code=$?
    local rollback_status=0
    if [[ ${INSTALL_ACTIVE} -eq 1 && ${BACKUP_READY} -eq 1 ]]; then
        echo "[OS-UPDATE] Installation failed (exit ${exit_code}); restoring previous OS files from snapshot..." >&2
        if [[ -x "${SCRIPT_DIR}/os-rollback.sh" ]]; then
            OS_UPDATE_STATE_DIR="${STATE_DIR}" \
            OS_UPDATE_CACHE_DIR="${CACHE_DIR}" \
            OS_UPDATE_INSTALL_PREFIX="${INSTALL_PREFIX}" \
            OS_UPDATE_ETC_OS_DIR="${ETC_OS_DIR}" \
            OS_UPDATE_SYSTEMD_DIR="${SYSTEMD_DIR}" \
            OS_UPDATE_PAM_DIR="${PAM_DIR}" \
            OS_UPDATE_PLYMOUTH_DIR="${PLYMOUTH_DIR}" \
            OS_UPDATE_ASSETS_DIR="${ASSETS_DIR}" \
            OS_UPDATE_APPS_DIR="${APPS_DIR}" \
            "${SCRIPT_DIR}/os-rollback.sh" "Installation failed (exit ${exit_code})" || rollback_status=$?
            if [[ ${rollback_status} -eq 0 ]]; then
                echo "[OS-UPDATE] Rollback to previous OS files completed. Logs preserved at ${LOG_FILE}." >&2
            else
                echo "[OS-UPDATE] CRITICAL: automatic rollback failed (exit ${rollback_status}). Manual recovery may be required. Snapshot: ${SNAPSHOT_DIR}; logs: ${LOG_FILE}." >&2
            fi
        else
            echo "[OS-UPDATE] CRITICAL: rollback helper is unavailable. Manual recovery may be required. Snapshot: ${SNAPSHOT_DIR}; logs: ${LOG_FILE}." >&2
        fi
    else
        echo "[OS-UPDATE] Update aborted before system installation (exit ${exit_code}). Running OS was not modified. Logs: ${LOG_FILE}" >&2
    fi
    exit "${exit_code}"
}
trap rollback_on_error ERR

check_free_space() {
    local target_dir="$1"
    mkdir -p "${target_dir}"
    local avail_kb
    avail_kb="$(df -Pk "${target_dir}" | awk 'NR==2 {print $4}')"
    if [[ -n "${avail_kb}" ]] && [[ "${avail_kb}" -lt "${MIN_FREE_KB}" ]]; then
        echo "Error: Insufficient disk space in ${target_dir} (${avail_kb} KB free, need ${MIN_FREE_KB} KB)." >&2
        exit 1
    fi
}

record_previous_commit() {
    if [[ -f "${STATE_DIR}/installed-commit" ]]; then
        tr -d '[:space:]' < "${STATE_DIR}/installed-commit"
    elif [[ -d "${SRC_DIR}/.git" ]]; then
        git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" rev-parse HEAD 2>/dev/null || true
    fi
}

echo "[STAGE:10] Checking environment, dependencies, and storage..."
for tool in cmake git c++ ctest; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        echo "Error: Required build/verification dependency '${tool}' is missing." >&2
        exit 1
    fi
done
APT_DL_BYTES=0
if [[ "${EUID}" -eq 0 ]] && command -v dpkg >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1; then
    MISSING_PKGS=()
    for pkg in qt6-webengine-dev qml6-module-qtwebengine qt6-image-formats-plugins qt6-svg-dev pipewire pipewire-pulse wireplumber pipewire-alsa libspa-0.2-modules pulseaudio-utils alsa-utils playerctl; do
        if ! dpkg -s "${pkg}" >/dev/null 2>&1; then
            MISSING_PKGS+=("${pkg}")
        fi
    done
    if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
        echo "[OS-UPDATE] Checking download size for missing packages: ${MISSING_PKGS[*]}..."
        DEBIAN_FRONTEND=noninteractive apt-get update -qq
        APT_DL_BYTES="$(apt-get -qq --print-uris install "${MISSING_PKGS[@]}" 2>/dev/null | awk '{s+=$3} END {printf "%.0f", s+0}')"
        echo "[DOWNLOAD_BYTES:0/${APT_DL_BYTES}]"
        echo "[OS-UPDATE] Installing missing packages (${APT_DL_BYTES} bytes)..."
        (
            while true; do
                RX_PART="$(du -sb /var/cache/apt/archives/partial 2>/dev/null | awk '{print $1}' || echo 0)"
                echo "[DOWNLOAD_BYTES:${RX_PART}/${APT_DL_BYTES}]"
                sleep 1
            done
        ) &
        APT_MON_PID=$!
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${MISSING_PKGS[@]}" || { kill "${APT_MON_PID}" 2>/dev/null || true; false; }
        kill "${APT_MON_PID}" 2>/dev/null || true
        wait "${APT_MON_PID}" 2>/dev/null || true
        echo "[DOWNLOAD_BYTES:${APT_DL_BYTES}/${APT_DL_BYTES}]"
        rm -f "${SRC_DIR}/build/CMakeCache.txt"
    fi
fi
check_free_space "${CACHE_DIR}"
check_free_space "${INSTALL_PREFIX}"

OLD_COMMIT="$(record_previous_commit)"
PACKAGE_MODE=0
STAGED_ROOT="${CACHE_DIR}/staged-root"

if [[ -n "${PACKAGE_FILE}" || -n "${MANIFEST_FILE}" ]]; then
    PACKAGE_MODE=1
    echo "[STAGE:20] Verifying prebuilt release package..."
    VERIFY_SCRIPT="${SCRIPT_DIR}/verify-package.sh"
    if [[ ! -x "${VERIFY_SCRIPT}" ]] && command -v os-verify-package >/dev/null 2>&1; then
        VERIFY_SCRIPT="$(command -v os-verify-package)"
    fi
    VERIFY_ARGS=(--manifest "${MANIFEST_FILE}" --package "${PACKAGE_FILE}")
    if [[ -n "${SIG_FILE}" ]]; then
        VERIFY_ARGS+=(--sig "${SIG_FILE}")
    fi
    if [[ "${REQUIRE_SIGNATURE}" == "1" ]]; then
        VERIFY_ARGS+=(--require-signature)
    fi
    if [[ "${ALLOW_RECOVERY_DOWNGRADE}" == "1" ]]; then
        VERIFY_ARGS+=(--allow-recovery-downgrade)
    fi
    "${VERIFY_SCRIPT}" "${VERIFY_ARGS[@]}"

    NEW_COMMIT="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("commit","pkg"))' "${MANIFEST_FILE}")"
    REQ_KB="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("required_disk_kb", 262144))' "${MANIFEST_FILE}")"
    MIN_FREE_KB="${REQ_KB}"
    check_free_space "${CACHE_DIR}"
    check_free_space "${INSTALL_PREFIX}"

    echo "[STAGE:45] Extracting verified package to staging area..."
    rm -rf "${STAGED_ROOT}"
    mkdir -p "${STAGED_ROOT}"
    tar -xzf "${PACKAGE_FILE}" -C "${STAGED_ROOT}"

    for req_bin in "${STAGED_ROOT}/usr/local/bin/os-shell" "${STAGED_ROOT}/usr/local/bin/os-boot-renderer" "${STAGED_ROOT}/usr/local/bin/os-display-probe"; do
        if [[ ! -s "${req_bin}" ]] || ! head -c 4 "${req_bin}" | grep -q $'\x7fELF'; then
            echo "Error: Staged package binary invalid or missing: ${req_bin}" >&2
            exit 1
        fi
    done
else
    echo "[STAGE:20] Downloading update (developer source mode)..."
GIT_BEFORE_BYTES="$(du -sb "${SRC_DIR}/.git" 2>/dev/null | awk '{print $1}' || echo 0)"
if [[ ! -d "${SRC_DIR}/.git" ]]; then
    rm -rf "${SRC_DIR}"
    git clone --branch "${UPDATE_BRANCH}" --single-branch "${REPO_URL}" "${SRC_DIR}"
else
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" checkout -- scripts/*.sh 2>/dev/null || true
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" fetch origin "${UPDATE_BRANCH}"
    git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" reset --hard "origin/${UPDATE_BRANCH}"
fi
GIT_AFTER_BYTES="$(du -sb "${SRC_DIR}/.git" 2>/dev/null | awk '{print $1}' || echo 0)"
GIT_DELTA_BYTES=$(( GIT_AFTER_BYTES > GIT_BEFORE_BYTES ? GIT_AFTER_BYTES - GIT_BEFORE_BYTES : 0 ))
TOTAL_DL_BYTES=$(( APT_DL_BYTES + GIT_DELTA_BYTES ))
echo "[DOWNLOAD_BYTES:${TOTAL_DL_BYTES}/${TOTAL_DL_BYTES}]"
chmod +x "${SRC_DIR}/scripts/"*.sh 2>/dev/null || true

echo "[STAGE:30] Verifying source and commit..."
NEW_COMMIT="$(git -c safe.directory="${SRC_DIR}" -C "${SRC_DIR}" rev-parse --verify HEAD)"
if [[ -z "${NEW_COMMIT}" ]]; then
    echo "Error: Unable to resolve downloaded commit SHA." >&2
    exit 1
fi

if [[ -n "${EXPECTED_COMMIT}" ]] && [[ "${NEW_COMMIT}" != "${EXPECTED_COMMIT}" ]]; then
    echo "Error: Downloaded commit (${NEW_COMMIT}) does not match expected commit (${EXPECTED_COMMIT})." >&2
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

GENERATOR_ARG=()
if command -v ninja >/dev/null 2>&1; then
    GENERATOR_ARG=(-G Ninja)
fi

echo "[STAGE:45] Configuring and building OS components..."
if [[ -f "${SRC_DIR}/build/CMakeCache.txt" ]] && grep -qE 'Qt6WebEngineQuick_FOUND:BOOL=FALSE|Qt6WebEngineQuick_DIR:PATH=.*NOTFOUND' "${SRC_DIR}/build/CMakeCache.txt"; then
    echo "[OS-UPDATE] Clearing stale CMakeCache.txt to re-detect Qt6::WebEngineQuick..."
    rm -f "${SRC_DIR}/build/CMakeCache.txt"
fi
touch "${SRC_DIR}/src/shell/shell.qrc" "${SRC_DIR}/src/probe/probe.qrc"
if ! cmake -S "${SRC_DIR}" -B "${SRC_DIR}/build" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release; then
    echo "[OS-UPDATE] Retrying CMake configure with a clean build directory..."
    rm -rf "${SRC_DIR}/build"
    cmake -S "${SRC_DIR}" -B "${SRC_DIR}/build" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release
fi
cmake --build "${SRC_DIR}/build" --parallel

echo "[STAGE:60] Running all automated tests..."
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}"
if ! ctest --test-dir "${SRC_DIR}/build" --output-on-failure; then
    echo "Error: Automated test suite failed during update verification. See ${LOG_FILE}." >&2
    exit 8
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
fi # end developer source mode

echo "[OS-UPDATE] Target commit: ${NEW_COMMIT}"

if [[ "${DRY_RUN}" == "1" ]]; then
    echo "[REBOOT_REQUIRED:0]"
    echo "[STAGE:100] Dry-run verification completed."
    exit 0
fi

echo "[STAGE:70] Creating persistent recoverable snapshot..."
rm -rf "${BACKUP_DIR}" "${SNAPSHOT_DIR}"
mkdir -p "${BACKUP_DIR}/bin" "${BACKUP_DIR}/etc_os" "${BACKUP_DIR}/assets" "${BACKUP_DIR}/plymouth" "${BACKUP_DIR}/apps"
for bin_name in os-shell os-boot-renderer os-display-probe os-photos os-system-monitor os-apply-update os-update os-verify-package os-health-check os-rollback; do
    if [[ -f "${INSTALL_PREFIX}/bin/${bin_name}" ]]; then
        cp -a "${INSTALL_PREFIX}/bin/${bin_name}" "${BACKUP_DIR}/bin/"
    fi
done
if [[ -d "${ETC_OS_DIR}" ]]; then
    cp -a "${ETC_OS_DIR}/." "${BACKUP_DIR}/etc_os/" || true
fi
if [[ -f "${SYSTEMD_DIR}/os-session.service" ]]; then
    cp -a "${SYSTEMD_DIR}/os-session.service" "${BACKUP_DIR}/os-session.service"
fi
if [[ -f "${PAM_DIR}/os-login" ]]; then
    cp -a "${PAM_DIR}/os-login" "${BACKUP_DIR}/os-login"
fi
if [[ -d "${ASSETS_DIR}" ]]; then
    cp -a "${ASSETS_DIR}/." "${BACKUP_DIR}/assets/" || true
fi
if [[ -d "${PLYMOUTH_DIR}" ]]; then
    cp -a "${PLYMOUTH_DIR}/." "${BACKUP_DIR}/plymouth/" || true
fi
for desktop_file in "${APPS_DIR}"/os-*.desktop; do
    if [[ -f "${desktop_file}" ]]; then
        cp -a "${desktop_file}" "${BACKUP_DIR}/apps/" || true
    fi
done
cp -a "${BACKUP_DIR}" "${SNAPSHOT_DIR}"
BACKUP_READY=1

cat > "${TX_FILE}" <<EOF
STATE=INSTALLING
TARGET_COMMIT=${NEW_COMMIT}
PREVIOUS_COMMIT=${OLD_COMMIT}
RECOVERY_ATTEMPTS=0
TIMESTAMP=$(date -Is)
EOF
sync

echo "[STAGE:80] Installing verified update..."
INSTALL_ACTIVE=1
if [[ -e "${PLYMOUTH_DIR}" ]] && [[ ! -d "${PLYMOUTH_DIR}" ]]; then
    rm -f "${PLYMOUTH_DIR}"
fi
mkdir -p "${PLYMOUTH_DIR}"

if [[ "${OS_UPDATE_SIMULATE_INSTALL_FAIL:-0}" == "1" ]]; then
    echo "Error: Simulated installation failure for rollback verification." >&2
    false
fi

if [[ "${PACKAGE_MODE}" -eq 1 ]]; then
    mkdir -p "${INSTALL_PREFIX}" "${ETC_OS_DIR}" "${SYSTEMD_DIR}" "${PAM_DIR}" "${ASSETS_DIR}" "${APPS_DIR}"
    if [[ -d "${STAGED_ROOT}/usr/local" ]]; then
        cp -a "${STAGED_ROOT}/usr/local/." "${INSTALL_PREFIX}/"
    fi
    if [[ -d "${STAGED_ROOT}/etc/os" ]]; then
        cp -a "${STAGED_ROOT}/etc/os/." "${ETC_OS_DIR}/"
    fi
    if [[ -f "${STAGED_ROOT}/etc/systemd/system/os-session.service" ]]; then
        cp -a "${STAGED_ROOT}/etc/systemd/system/os-session.service" "${SYSTEMD_DIR}/os-session.service"
    fi
    if [[ -f "${STAGED_ROOT}/etc/pam.d/os-login" ]]; then
        cp -a "${STAGED_ROOT}/etc/pam.d/os-login" "${PAM_DIR}/os-login"
    fi
    if [[ -d "${STAGED_ROOT}/usr/local/share/os/assets" ]]; then
        cp -a "${STAGED_ROOT}/usr/local/share/os/assets/." "${ASSETS_DIR}/"
    fi
    if [[ -d "${STAGED_ROOT}/usr/share/applications" ]]; then
        cp -a "${STAGED_ROOT}/usr/share/applications/." "${APPS_DIR}/"
    fi
else
    cmake --install "${SRC_DIR}/build" --prefix "${INSTALL_PREFIX}"
    install -m 0755 "${SRC_DIR}/scripts/apply-update.sh" "${INSTALL_PREFIX}/bin/os-apply-update"
    install -m 0755 "${SRC_DIR}/scripts/verify-package.sh" "${INSTALL_PREFIX}/bin/os-verify-package"
    install -m 0755 "${SRC_DIR}/scripts/os-health-check.sh" "${INSTALL_PREFIX}/bin/os-health-check"
    install -m 0755 "${SRC_DIR}/scripts/os-rollback.sh" "${INSTALL_PREFIX}/bin/os-rollback"
fi
sync

echo "[STAGE:90] Verifying installed components and services..."
INSTALLED_BINS=(
    "${INSTALL_PREFIX}/bin/os-shell"
    "${INSTALL_PREFIX}/bin/os-boot-renderer"
    "${INSTALL_PREFIX}/bin/os-display-probe"
    "${INSTALL_PREFIX}/bin/os-apply-update"
    "${INSTALL_PREFIX}/bin/os-update"
)
for b in "${INSTALLED_BINS[@]}"; do
    if [[ ! -s "${b}" ]]; then
        echo "Error: Expected installed file missing or empty: ${b}." >&2
        exit 1
    fi
done
for b in "${INSTALL_PREFIX}/bin/os-shell" "${INSTALL_PREFIX}/bin/os-boot-renderer" "${INSTALL_PREFIX}/bin/os-display-probe"; do
    if ! head -c 4 "${b}" | grep -q $'\x7fELF'; then
        echo "Error: Installed binary verification failed for ${b}." >&2
        exit 1
    fi
done

if [[ ! -s /etc/systemd/system/os-session.service ]] || [[ ! -s /etc/pam.d/os-login ]]; then
    if [[ "${OS_UPDATE_SYSTEMCTL_DISABLE:-0}" != "1" ]]; then
        echo "Error: Required systemd or PAM configuration missing after install." >&2
        exit 1
    fi
fi

chmod 0755 "${INSTALL_PREFIX}/bin/os-shell" "${INSTALL_PREFIX}/bin/os-boot-renderer" "${INSTALL_PREFIX}/bin/os-display-probe" "${INSTALL_PREFIX}/bin/os-apply-update" "${INSTALL_PREFIX}/bin/os-update"

if [[ "${OS_UPDATE_SKIP_SUDOERS:-0}" != "1" ]]; then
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
fi

if [[ "${OS_UPDATE_SYSTEMCTL_DISABLE:-0}" != "1" ]]; then
    systemctl daemon-reload
    systemd-analyze verify /etc/systemd/system/os-session.service || true

    if [[ -f /etc/initramfs-tools/hooks/os-boot-renderer ]] && [[ -f /etc/initramfs-tools/scripts/init-top/os-boot-renderer ]]; then
        install -m 0755 "${SRC_DIR}/initramfs/hooks/os-boot-renderer" /etc/initramfs-tools/hooks/os-boot-renderer
        install -m 0755 "${SRC_DIR}/initramfs/scripts/init-top/os-boot-renderer" /etc/initramfs-tools/scripts/init-top/os-boot-renderer
        if command -v update-initramfs >/dev/null 2>&1; then
            update-initramfs -u
        fi
    fi
fi

printf '%s\n' "${NEW_COMMIT}" > "${STATE_DIR}/installed-commit"
sed -i 's/^STATE=.*/STATE=PENDING_HEALTH_CHECK/' "${TX_FILE}" 2>/dev/null || true
sync
INSTALL_ACTIVE=0

REBOOT_REQUIRED=0
if [[ "${PACKAGE_MODE}" -eq 1 ]]; then
    REBOOT_REQUIRED=1
elif [[ -f /run/reboot-required ]]; then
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
