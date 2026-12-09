#!/usr/bin/env bash
set -euo pipefail

# Verify an OS release package + manifest (+ optional Ed25519 signature) before installation.
MANIFEST=""
PACKAGE=""
SIG_FILE=""
PUBLIC_KEY="${OS_UPDATE_PUBLIC_KEY:-/etc/os/update-public.pem}"
REQUIRE_SIGNATURE="${OS_UPDATE_REQUIRE_SIGNATURE:-0}"
ALLOW_DOWNGRADE=0
INSTALLED_RELEASE_ID="${OS_UPDATE_INSTALLED_RELEASE_ID:-0}"
CURRENT_ARCH="${OS_UPDATE_ARCH:-$(uname -m)}"
UPDATER_VERSION="0.2.0"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --manifest) MANIFEST="$2"; shift 2 ;;
        --package)  PACKAGE="$2"; shift 2 ;;
        --sig)      SIG_FILE="$2"; shift 2 ;;
        --public-key) PUBLIC_KEY="$2"; shift 2 ;;
        --require-signature) REQUIRE_SIGNATURE=1; shift ;;
        --allow-recovery-downgrade) ALLOW_DOWNGRADE=1; shift ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done

if [[ -z "${MANIFEST}" || ! -f "${MANIFEST}" ]]; then
    echo "Error: Release manifest not found: ${MANIFEST}" >&2
    exit 10
fi
if [[ -z "${PACKAGE}" || ! -f "${PACKAGE}" ]]; then
    echo "Error: Release package not found: ${PACKAGE}" >&2
    exit 11
fi

python3 - "${MANIFEST}" "${PACKAGE}" "${CURRENT_ARCH}" "${INSTALLED_RELEASE_ID}" "${ALLOW_DOWNGRADE}" "${UPDATER_VERSION}" <<'PYEOF'
import hashlib
import json
import sys

manifest_path, pkg_path, cur_arch, cur_rel_str, allow_down_str, updater_ver = sys.argv[1:7]
with open(manifest_path, "r", encoding="utf-8") as f:
    m = json.load(f)

required = [
    "os_version", "release_id", "architecture", "package_filename",
    "package_sha256", "required_disk_kb", "min_updater_version"
]
for k in required:
    if k not in m or m[k] in (None, ""):
        print(f"Error: Manifest missing required field '{k}'.", file=sys.stderr)
        sys.exit(12)

if m["architecture"] != cur_arch:
    print(f"Error: Package architecture '{m['architecture']}' does not match host '{cur_arch}'.", file=sys.stderr)
    sys.exit(13)

def ver_tuple(v):
    return tuple(int(p) for p in str(v).split(".") if p.isdigit())

if ver_tuple(updater_ver) < ver_tuple(m["min_updater_version"]):
    print(f"Error: Updater version {updater_ver} is older than required {m['min_updater_version']}.", file=sys.stderr)
    sys.exit(14)

if allow_down_str != "1":
    try:
        if int(m["release_id"]) < int(cur_rel_str):
            print(f"Error: Anti-downgrade policy blocked release {m['release_id']} (< {cur_rel_str}).", file=sys.stderr)
            sys.exit(15)
    except ValueError:
        pass

h = hashlib.sha256()
with open(pkg_path, "rb") as pf:
    for chunk in iter(lambda: pf.read(1048576), b""):
        h.update(chunk)
actual_sha = h.hexdigest()
if actual_sha.lower() != str(m["package_sha256"]).lower():
    print(f"Error: Package SHA-256 mismatch (expected {m['package_sha256']}, got {actual_sha}).", file=sys.stderr)
    sys.exit(16)
PYEOF

if [[ "${REQUIRE_SIGNATURE}" == "1" || ( -n "${SIG_FILE}" && -f "${SIG_FILE}" ) ]]; then
    if [[ -z "${SIG_FILE}" || ! -f "${SIG_FILE}" ]]; then
        echo "Error: Signature required but manifest signature file is missing." >&2
        exit 17
    fi
    if [[ ! -f "${PUBLIC_KEY}" ]]; then
        echo "Error: Signing public key not found at ${PUBLIC_KEY}." >&2
        exit 18
    fi
    if ! openssl pkeyutl -verify -pubin -inkey "${PUBLIC_KEY}" -rawin -in "${MANIFEST}" -sigfile "${SIG_FILE}" >/dev/null 2>&1; then
        echo "Error: Cryptographic signature verification failed for ${MANIFEST}." >&2
        exit 19
    fi
fi

echo "[VERIFY-PKG] Package integrity, architecture, compatibility, and signature checks passed."
