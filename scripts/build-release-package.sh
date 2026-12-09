#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${1:-${ROOT_DIR}/build}"
OUT_DIR="${2:-${ROOT_DIR}/dist}"
OS_VERSION="${OS_RELEASE_VERSION:-0.2.0}"
SIGNING_KEY="${OS_RELEASE_SIGNING_KEY:-}"

if [[ ! -d "${BUILD_DIR}" ]]; then
    echo "Error: Build directory '${BUILD_DIR}' does not exist. Run verify-release.sh first." >&2
    exit 1
fi

ARCH="$(uname -m)"
COMMIT_SHORT="$(git -C "${ROOT_DIR}" rev-parse --short=7 HEAD 2>/dev/null || echo 'unknown')"
RELEASE_ID="$(date -u +%Y%m%d%H%M%S)"
PKG_NAME="os-2-release-${OS_VERSION}-${ARCH}-${COMMIT_SHORT}.tar.gz"
STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGING_DIR}"' EXIT

mkdir -p "${OUT_DIR}"
DESTDIR="${STAGING_DIR}/root" cmake --install "${BUILD_DIR}" --prefix /usr/local >/dev/null
install -m 0755 "${ROOT_DIR}/scripts/apply-update.sh" "${STAGING_DIR}/root/usr/local/bin/os-apply-update"
install -m 0755 "${ROOT_DIR}/scripts/verify-package.sh" "${STAGING_DIR}/root/usr/local/bin/os-verify-package"
install -m 0755 "${ROOT_DIR}/scripts/os-health-check.sh" "${STAGING_DIR}/root/usr/local/bin/os-health-check"
install -m 0755 "${ROOT_DIR}/scripts/os-rollback.sh" "${STAGING_DIR}/root/usr/local/bin/os-rollback"

PKG_PATH="${OUT_DIR}/${PKG_NAME}"
tar -C "${STAGING_DIR}/root" -czf "${PKG_PATH}" .

PKG_SHA256="$(sha256sum "${PKG_PATH}" | awk '{print $1}')"
PKG_BYTES="$(stat -c '%s' "${PKG_PATH}")"
UNPACKED_KB="$(du -sk "${STAGING_DIR}/root" | awk '{print $1}')"
REQ_DISK_KB="$(( UNPACKED_KB * 2 + 65536 ))"

SIG_ALG="sha256-unsigned-dev"
if [[ -n "${SIGNING_KEY}" && -f "${SIGNING_KEY}" ]]; then
    SIG_ALG="openssl-ed25519"
fi

MANIFEST_PATH="${OUT_DIR}/manifest.json"
cat > "${MANIFEST_PATH}" <<EOF
{
  "os_version": "${OS_VERSION}",
  "release_id": "${RELEASE_ID}",
  "commit": "${COMMIT_SHORT}",
  "architecture": "${ARCH}",
  "supported_base_versions": ["0.1.0", "0.2.0"],
  "min_updater_version": "0.1.0",
  "required_disk_kb": ${REQ_DISK_KB},
  "package_filename": "${PKG_NAME}",
  "package_size_bytes": ${PKG_BYTES},
  "package_sha256": "${PKG_SHA256}",
  "reboot_required": true,
  "signature_algorithm": "${SIG_ALG}",
  "created_at": "$(date -u -Is)",
  "release_notes": "Project OS ${OS_VERSION} (${COMMIT_SHORT})"
}
EOF

if [[ "${SIG_ALG}" == "openssl-ed25519" ]]; then
    if ! command -v openssl >/dev/null 2>&1; then
        echo "Error: openssl is required to sign release manifests." >&2
        exit 1
    fi
    openssl pkeyutl -sign -inkey "${SIGNING_KEY}" -rawin -in "${MANIFEST_PATH}" -out "${OUT_DIR}/manifest.sig"
    echo "[RELEASE] Signed manifest with Ed25519 -> ${OUT_DIR}/manifest.sig"
fi

echo "[RELEASE] Built package: ${PKG_PATH} (${PKG_BYTES} bytes, sha256=${PKG_SHA256})"
echo "[RELEASE] Manifest     : ${MANIFEST_PATH}"
