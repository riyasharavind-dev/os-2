#!/usr/bin/env bash
set -euo pipefail

# Failure-injection test suite for release package verification, rollback, and recovery bounds.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

mkdir -p "${TMP}/staged/usr/local/bin" "${TMP}/state" "${TMP}/cache" \
         "${TMP}/prefix/bin" "${TMP}/etc_os" "${TMP}/systemd" "${TMP}/pam" \
         "${TMP}/assets" "${TMP}/plymouth" "${TMP}/apps" "${TMP}/home/user"

# Create synthetic ELF header + dummy executable for package
printf '\x7fELF_NEW_SHELL' > "${TMP}/staged/usr/local/bin/os-shell"
printf '\x7fELF_NEW_BOOT'  > "${TMP}/staged/usr/local/bin/os-boot-renderer"
printf '\x7fELF_NEW_PROBE' > "${TMP}/staged/usr/local/bin/os-display-probe"
chmod +x "${TMP}/staged/usr/local/bin/"*

PKG="${TMP}/test-release.tar.gz"
tar -C "${TMP}/staged" -czf "${PKG}" .
SHA="$(sha256sum "${PKG}" | awk '{print $1}')"
ARCH="$(uname -m)"

MANIFEST="${TMP}/manifest.json"
cat > "${MANIFEST}" <<EOF
{
  "os_version": "0.2.0",
  "release_id": "20261209180000",
  "commit": "abcdef1",
  "architecture": "${ARCH}",
  "supported_base_versions": ["0.1.0"],
  "min_updater_version": "0.1.0",
  "required_disk_kb": 1024,
  "package_filename": "test-release.tar.gz",
  "package_sha256": "${SHA}",
  "reboot_required": true
}
EOF

# 1. Valid verification
"${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${PKG}"

# 2. Corrupted package rejected
cp "${PKG}" "${TMP}/corrupt.tar.gz"
printf 'CORRUPT' >> "${TMP}/corrupt.tar.gz"
if "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${TMP}/corrupt.tar.gz" 2>/dev/null; then
    echo "FAIL: corrupted package was not rejected" >&2
    exit 1
fi

# 3. Wrong architecture rejected
sed "s/\"${ARCH}\"/\"riscv99\"/" "${MANIFEST}" > "${TMP}/bad-arch.json"
if "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${TMP}/bad-arch.json" --package "${PKG}" 2>/dev/null; then
    echo "FAIL: wrong architecture was not rejected" >&2
    exit 1
fi

# 4. Anti-downgrade rejected unless recovery flag passed
if OS_UPDATE_INSTALLED_RELEASE_ID="20990101000000" "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${PKG}" 2>/dev/null; then
    echo "FAIL: downgrade was not rejected" >&2
    exit 1
fi
OS_UPDATE_INSTALLED_RELEASE_ID="20990101000000" "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${PKG}" --allow-recovery-downgrade

# 5. Ed25519 signature verification + invalid signature rejection
if command -v openssl >/dev/null 2>&1; then
    openssl genpkey -algorithm ed25519 -out "${TMP}/priv.pem" 2>/dev/null
    openssl pkey -in "${TMP}/priv.pem" -pubout -out "${TMP}/pub.pem" 2>/dev/null
    openssl pkeyutl -sign -inkey "${TMP}/priv.pem" -rawin -in "${MANIFEST}" -out "${TMP}/manifest.sig"
    "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${PKG}" --sig "${TMP}/manifest.sig" --public-key "${TMP}/pub.pem" --require-signature

    printf 'X' >> "${TMP}/manifest.sig"
    if "${ROOT_DIR}/scripts/verify-package.sh" --manifest "${MANIFEST}" --package "${PKG}" --sig "${TMP}/manifest.sig" --public-key "${TMP}/pub.pem" --require-signature 2>/dev/null; then
        echo "FAIL: tampered signature was not rejected" >&2
        exit 1
    fi
fi

# 6. Simulated install failure -> automatic rollback + user data untouched
printf '\x7fELF_PREV_SHELL' > "${TMP}/prefix/bin/os-shell"
printf 'USER_DOC_KEEP' > "${TMP}/home/user/notes.txt"
chmod +x "${TMP}/prefix/bin/os-shell"

set +e
OS_UPDATE_ALLOW_NONROOT=1 \
OS_UPDATE_CACHE_DIR="${TMP}/cache" \
OS_UPDATE_STATE_DIR="${TMP}/state" \
OS_UPDATE_LOG_FILE="${TMP}/update.log" \
OS_UPDATE_LOCK_FILE="${TMP}/update.lock" \
OS_UPDATE_INSTALL_PREFIX="${TMP}/prefix" \
OS_UPDATE_ETC_OS_DIR="${TMP}/etc_os" \
OS_UPDATE_SYSTEMD_DIR="${TMP}/systemd" \
OS_UPDATE_PAM_DIR="${TMP}/pam" \
OS_UPDATE_PLYMOUTH_DIR="${TMP}/plymouth" \
OS_UPDATE_ASSETS_DIR="${TMP}/assets" \
OS_UPDATE_APPS_DIR="${TMP}/apps" \
OS_UPDATE_SYSTEMCTL_DISABLE=1 \
OS_UPDATE_SKIP_SUDOERS=1 \
OS_UPDATE_SIMULATE_INSTALL_FAIL=1 \
"${ROOT_DIR}/scripts/apply-update.sh" --package "${PKG}" --manifest "${MANIFEST}"
RC=$?
set -e
test "${RC}" -ne 0
grep -q 'ELF_PREV_SHELL' "${TMP}/prefix/bin/os-shell"
grep -q 'USER_DOC_KEEP' "${TMP}/home/user/notes.txt"
grep -q 'ROLLED_BACK' "${TMP}/state/last-rollback"

# 7. Bounded recovery limit prevents infinite rollback loops
OS_UPDATE_STATE_DIR="${TMP}/state" OS_UPDATE_INSTALL_PREFIX="${TMP}/prefix" OS_UPDATE_SYSTEMCTL_DISABLE=1 "${ROOT_DIR}/scripts/os-rollback.sh" "Second attempt"
if OS_UPDATE_STATE_DIR="${TMP}/state" OS_UPDATE_INSTALL_PREFIX="${TMP}/prefix" OS_UPDATE_SYSTEMCTL_DISABLE=1 "${ROOT_DIR}/scripts/os-rollback.sh" "Third attempt" 2>/dev/null; then
    echo "FAIL: rollback loop limit did not trigger" >&2
    exit 1
fi
grep -q 'RECOVERY_LIMIT_REACHED' "${TMP}/state/last-rollback"

# 8. Rolling back to a snapshot from before os-update removes the new command
mkdir -p "${TMP}/old-state/rollback-snapshot/bin" "${TMP}/old-prefix/bin"
printf 'NEW_OS_UPDATE' > "${TMP}/old-prefix/bin/os-update"
OS_UPDATE_STATE_DIR="${TMP}/old-state" \
OS_UPDATE_INSTALL_PREFIX="${TMP}/old-prefix" \
OS_UPDATE_SYSTEMCTL_DISABLE=1 \
"${ROOT_DIR}/scripts/os-rollback.sh" "Rollback to an older installation"
if [[ -e "${TMP}/old-prefix/bin/os-update" ]]; then
    echo "FAIL: rollback retained os-update absent from the previous snapshot" >&2
    exit 1
fi

echo "[TEST-UPDATE-PIPELINE] All package verification, signature, rollback, and loop-bound tests passed."
