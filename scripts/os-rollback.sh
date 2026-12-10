#!/usr/bin/env bash
set -euo pipefail

# Failure-safe rollback script.
# Restores coherent previous OS snapshot without touching /home or user data,
# and enforces a bounded recovery limit (MAX_RECOVERY_ATTEMPTS=2) to prevent
# infinite reboot/rollback loops.

STATE_DIR="${OS_UPDATE_STATE_DIR:-/var/lib/os-update}"
CACHE_DIR="${OS_UPDATE_CACHE_DIR:-/var/cache/os-update}"
SNAPSHOT_DIR="${STATE_DIR}/rollback-snapshot"
if [[ ! -d "${SNAPSHOT_DIR}" && -d "${CACHE_DIR}/backup" ]]; then
    SNAPSHOT_DIR="${CACHE_DIR}/backup"
fi

INSTALL_PREFIX="${OS_UPDATE_INSTALL_PREFIX:-/usr/local}"
ETC_OS_DIR="${OS_UPDATE_ETC_OS_DIR:-/etc/os}"
SYSTEMD_DIR="${OS_UPDATE_SYSTEMD_DIR:-/etc/systemd/system}"
PAM_DIR="${OS_UPDATE_PAM_DIR:-/etc/pam.d}"
PLYMOUTH_DIR="${OS_UPDATE_PLYMOUTH_DIR:-/usr/share/plymouth/themes/os-minimal}"
ASSETS_DIR="${OS_UPDATE_ASSETS_DIR:-/usr/share/os/assets}"
APPS_DIR="${OS_UPDATE_APPS_DIR:-/usr/share/applications}"
REASON="${1:-Automatic recovery triggered}"
MAX_RECOVERY_ATTEMPTS="${OS_UPDATE_MAX_RECOVERY_ATTEMPTS:-2}"

TX_FILE="${STATE_DIR}/update-transaction"
ATTEMPTS=0
PREV_COMMIT=""
TARGET_COMMIT=""
if [[ -f "${TX_FILE}" ]]; then
    ATTEMPTS="$(grep -E '^RECOVERY_ATTEMPTS=' "${TX_FILE}" | head -n1 | cut -d= -f2 || echo 0)"
    PREV_COMMIT="$(grep -E '^PREVIOUS_COMMIT=' "${TX_FILE}" | head -n1 | cut -d= -f2 || true)"
    TARGET_COMMIT="$(grep -E '^TARGET_COMMIT=' "${TX_FILE}" | head -n1 | cut -d= -f2 || true)"
fi
ATTEMPTS="${ATTEMPTS:-0}"

if [[ "${ATTEMPTS}" -ge "${MAX_RECOVERY_ATTEMPTS}" ]]; then
    echo "[ROLLBACK] Recovery limit (${MAX_RECOVERY_ATTEMPTS}) reached; refusing further automatic rollback loop." >&2
    cat > "${STATE_DIR}/last-rollback" <<EOF
STATUS=RECOVERY_LIMIT_REACHED
REASON=${REASON}
ATTEMPTS=${ATTEMPTS}
TIMESTAMP=$(date -Is)
EOF
    exit 30
fi

if [[ ! -d "${SNAPSHOT_DIR}" ]]; then
    echo "[ROLLBACK] Error: No rollback snapshot found at ${SNAPSHOT_DIR}." >&2
    exit 31
fi

if [[ ! -f "${SNAPSHOT_DIR}/bin/os-update" ]]; then
    rm -f "${INSTALL_PREFIX}/bin/os-update"
fi

NEXT_ATTEMPTS=$(( ATTEMPTS + 1 ))
if [[ -f "${TX_FILE}" ]]; then
    sed -i "s/^RECOVERY_ATTEMPTS=.*/RECOVERY_ATTEMPTS=${NEXT_ATTEMPTS}/" "${TX_FILE}" 2>/dev/null || true
    sed -i "s/^STATE=.*/STATE=ROLLING_BACK/" "${TX_FILE}" 2>/dev/null || true
fi

if [[ -d "${SNAPSHOT_DIR}/bin" ]]; then
    mkdir -p "${INSTALL_PREFIX}/bin"
    cp -a "${SNAPSHOT_DIR}/bin/." "${INSTALL_PREFIX}/bin/"
fi
if [[ -d "${SNAPSHOT_DIR}/etc_os" ]]; then
    mkdir -p "${ETC_OS_DIR}"
    cp -a "${SNAPSHOT_DIR}/etc_os/." "${ETC_OS_DIR}/"
fi
if [[ -f "${SNAPSHOT_DIR}/os-session.service" ]]; then
    mkdir -p "${SYSTEMD_DIR}"
    cp -a "${SNAPSHOT_DIR}/os-session.service" "${SYSTEMD_DIR}/os-session.service"
fi
if [[ -f "${SNAPSHOT_DIR}/os-login" ]]; then
    mkdir -p "${PAM_DIR}"
    cp -a "${SNAPSHOT_DIR}/os-login" "${PAM_DIR}/os-login"
fi
if [[ -d "${SNAPSHOT_DIR}/assets" ]]; then
    mkdir -p "${ASSETS_DIR}"
    cp -a "${SNAPSHOT_DIR}/assets/." "${ASSETS_DIR}/"
fi
if [[ -d "${SNAPSHOT_DIR}/plymouth" ]]; then
    mkdir -p "${PLYMOUTH_DIR}"
    cp -a "${SNAPSHOT_DIR}/plymouth/." "${PLYMOUTH_DIR}/"
fi
if [[ -d "${SNAPSHOT_DIR}/apps" ]]; then
    mkdir -p "${APPS_DIR}"
    cp -a "${SNAPSHOT_DIR}/apps/." "${APPS_DIR}/"
fi

if [[ -n "${PREV_COMMIT}" ]]; then
    printf '%s\n' "${PREV_COMMIT}" > "${STATE_DIR}/installed-commit"
fi
rm -f "${STATE_DIR}/pending-verification"
if [[ -f "${TX_FILE}" ]]; then
    sed -i "s/^STATE=.*/STATE=ROLLED_BACK/" "${TX_FILE}" 2>/dev/null || true
fi

cat > "${STATE_DIR}/last-rollback" <<EOF
STATUS=ROLLED_BACK
REASON=${REASON}
PREVIOUS_COMMIT=${PREV_COMMIT}
FAILED_COMMIT=${TARGET_COMMIT}
ATTEMPTS=${NEXT_ATTEMPTS}
TIMESTAMP=$(date -Is)
EOF

if [[ "${OS_UPDATE_SYSTEMCTL_DISABLE:-0}" != "1" ]] && command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload 2>/dev/null || true
fi
sync

echo "[ROLLBACK] Restored previous OS snapshot (${PREV_COMMIT:-unknown}) cleanly. User data untouched."
exit 0
