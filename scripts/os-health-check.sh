#!/usr/bin/env bash
set -euo pipefail

# Post-update OS health check script.
# Validates core binaries, PAM/systemd configs, and active session service.

INSTALL_PREFIX="${OS_UPDATE_INSTALL_PREFIX:-/usr/local}"
SYSTEMD_DIR="${OS_UPDATE_SYSTEMD_DIR:-/etc/systemd/system}"
PAM_DIR="${OS_UPDATE_PAM_DIR:-/etc/pam.d}"
STATE_DIR="${OS_UPDATE_STATE_DIR:-/var/lib/os-update}"
LOG_FILE="${OS_UPDATE_LOG_FILE:-/var/log/os-update.log}"

REQUIRED_ELFS=(
    "${INSTALL_PREFIX}/bin/os-shell"
    "${INSTALL_PREFIX}/bin/os-boot-renderer"
    "${INSTALL_PREFIX}/bin/os-display-probe"
)

for bin in "${REQUIRED_ELFS[@]}"; do
    if [[ ! -s "${bin}" ]] || ! head -c 4 "${bin}" | grep -q $'\x7fELF'; then
        echo "[HEALTH-CHECK] Failed: Invalid or missing binary ${bin}" >&2
        exit 21
    fi
done

if [[ ! -x "${INSTALL_PREFIX}/bin/os-apply-update" ]]; then
    echo "[HEALTH-CHECK] Failed: Missing executable ${INSTALL_PREFIX}/bin/os-apply-update" >&2
    exit 22
fi
if [[ ! -x "${INSTALL_PREFIX}/bin/os-update" ]]; then
    echo "[HEALTH-CHECK] Failed: Missing executable ${INSTALL_PREFIX}/bin/os-update" >&2
    exit 22
fi

if [[ "${OS_UPDATE_SYSTEMCTL_DISABLE:-0}" != "1" ]]; then
    if [[ ! -s "${SYSTEMD_DIR}/os-session.service" ]] || [[ ! -s "${PAM_DIR}/os-login" ]]; then
        echo "[HEALTH-CHECK] Failed: Required systemd unit or PAM config missing." >&2
        exit 23
    fi
    if command -v systemctl >/dev/null 2>&1; then
        if ! systemctl is-active --quiet os-session.service; then
            echo "[HEALTH-CHECK] Failed: os-session.service is not active." >&2
            exit 24
        fi
    fi
fi

# Mark pending update transaction verified if present
TX_FILE="${STATE_DIR}/update-transaction"
if [[ -f "${TX_FILE}" ]]; then
    sed -i 's/^STATE=.*/STATE=VERIFIED/' "${TX_FILE}" 2>/dev/null || true
fi
rm -f "${STATE_DIR}/pending-verification"

echo "[HEALTH-CHECK] Passed at $(date -Is)."
exit 0
