#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build"
CLEAN_BUILD=0
SKIP_INSTALL_CHECK=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --build-dir)
            BUILD_DIR="$2"
            shift 2
            ;;
        --clean)
            CLEAN_BUILD=1
            shift
            ;;
        --skip-install-check)
            SKIP_INSTALL_CHECK=1
            shift
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

echo "[VERIFY] Checking required build tools..."
for tool in cmake c++ ctest pkg-config; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        echo "Error: Required build tool '${tool}' is missing." >&2
        exit 1
    fi
done

echo "[VERIFY] Checking required source, service, asset, and config files..."
REQUIRED_FILES=(
    "${ROOT_DIR}/CMakeLists.txt"
    "${ROOT_DIR}/src/shell/main.cpp"
    "${ROOT_DIR}/src/shell/CMakeLists.txt"
    "${ROOT_DIR}/src/probe/CMakeLists.txt"
    "${ROOT_DIR}/systemd/os-session.service.in"
    "${ROOT_DIR}/config/pam/os-login"
    "${ROOT_DIR}/config/os.conf"
    "${ROOT_DIR}/config/desktop.conf"
    "${ROOT_DIR}/config/applications/os-settings.desktop"
    "${ROOT_DIR}/config/applications/os-files.desktop"
    "${ROOT_DIR}/config/applications/os-browser.desktop"
    "${ROOT_DIR}/config/applications/os-photos.desktop"
    "${ROOT_DIR}/config/applications/os-system-monitor.desktop"
    "${ROOT_DIR}/assets/logo.png"
    "${ROOT_DIR}/assets/wallpaper.png"
    "${ROOT_DIR}/assets/settings.png"
    "${ROOT_DIR}/assets/files.png"
    "${ROOT_DIR}/plymouth/os-minimal/os-minimal.plymouth"
    "${ROOT_DIR}/plymouth/os-minimal/os-minimal.script"
    "${ROOT_DIR}/scripts/apply-update.sh"
    "${ROOT_DIR}/scripts/os-update.sh"
    "${ROOT_DIR}/scripts/test-os-update.sh"
    "${ROOT_DIR}/scripts/install.sh"
)
for f in "${REQUIRED_FILES[@]}"; do
    if [[ ! -s "${f}" ]]; then
        echo "Error: Required file missing or empty: ${f}" >&2
        exit 1
    fi
done

if [[ ${CLEAN_BUILD} -eq 1 ]]; then
    echo "[VERIFY] Cleaning build directory ${BUILD_DIR}..."
    rm -rf "${BUILD_DIR}"
fi

if [[ -f "${BUILD_DIR}/CMakeCache.txt" ]] && grep -qE 'Qt6WebEngineQuick_FOUND:BOOL=FALSE|Qt6WebEngineQuick_DIR:PATH=.*NOTFOUND' "${BUILD_DIR}/CMakeCache.txt"; then
    echo "[VERIFY] Clearing stale CMakeCache.txt to re-detect Qt6::WebEngineQuick..."
    rm -f "${BUILD_DIR}/CMakeCache.txt"
fi

GENERATOR_ARG=()
if command -v ninja >/dev/null 2>&1; then
    GENERATOR_ARG=(-G Ninja)
fi

touch "${ROOT_DIR}/src/shell/shell.qrc" "${ROOT_DIR}/src/probe/probe.qrc"

echo "[VERIFY] Configuring CMake (Release)..."
if ! cmake -S "${ROOT_DIR}" -B "${BUILD_DIR}" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release; then
    echo "[VERIFY] CMake configure failed; retrying from clean build directory..."
    rm -rf "${BUILD_DIR}"
    cmake -S "${ROOT_DIR}" -B "${BUILD_DIR}" "${GENERATOR_ARG[@]}" -DCMAKE_BUILD_TYPE=Release
fi

echo "[VERIFY] Building all targets..."
cmake --build "${BUILD_DIR}" --parallel

echo "[VERIFY] Running full CTest suite..."
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}"
ctest --test-dir "${BUILD_DIR}" --output-on-failure

echo "[VERIFY] Checking local updater dirty-tree protection..."
bash "${ROOT_DIR}/scripts/test-os-update.sh"
bash "${ROOT_DIR}/scripts/test-update-pipeline.sh"

BUILT_BINS=(
    "${BUILD_DIR}/src/shell/os-shell"
    "${BUILD_DIR}/src/bootgfx/os-boot-renderer"
    "${BUILD_DIR}/src/probe/os-display-probe"
)
for b in "${BUILT_BINS[@]}"; do
    if [[ ! -s "${b}" ]] || ! head -c 4 "${b}" | grep -q $'\x7fELF'; then
        echo "Error: Built binary verification failed for ${b}" >&2
        exit 1
    fi
done

if [[ ${SKIP_INSTALL_CHECK} -eq 0 ]]; then
    echo "[VERIFY] Verifying staged installation layout (DESTDIR)..."
    STAGING_DIR="$(mktemp -d)"
    trap 'rm -rf "${STAGING_DIR}"' EXIT
    DESTDIR="${STAGING_DIR}" cmake --install "${BUILD_DIR}" --prefix /usr/local >/dev/null

    STAGED_FILES=(
        "${STAGING_DIR}/usr/local/bin/os-shell"
        "${STAGING_DIR}/usr/local/bin/os-photos"
        "${STAGING_DIR}/usr/local/bin/os-boot-renderer"
        "${STAGING_DIR}/usr/local/bin/os-display-probe"
        "${STAGING_DIR}/usr/local/bin/os-apply-update"
        "${STAGING_DIR}/usr/local/bin/os-update"
        "${STAGING_DIR}/etc/systemd/system/os-session.service"
        "${STAGING_DIR}/etc/pam.d/os-login"
        "${STAGING_DIR}/etc/os/os.conf"
        "${STAGING_DIR}/etc/os/desktop.conf"
        "${STAGING_DIR}/usr/share/applications/os-settings.desktop"
        "${STAGING_DIR}/usr/share/applications/os-files.desktop"
        "${STAGING_DIR}/usr/share/applications/os-browser.desktop"
        "${STAGING_DIR}/usr/share/applications/os-photos.desktop"
        "${STAGING_DIR}/usr/share/os/assets/logo.png"
        "${STAGING_DIR}/usr/share/plymouth/themes/os-minimal/os-minimal.plymouth"
    )
    for sf in "${STAGED_FILES[@]}"; do
        if [[ ! -s "${sf}" ]]; then
            echo "Error: Staged install check failed; missing ${sf}" >&2
            exit 1
        fi
    done
    if [[ ! -x "${STAGING_DIR}/usr/local/bin/os-update" ]]; then
        echo "Error: Staged os-update command is not executable." >&2
        exit 1
    fi

    if ! grep -q '^ExecStart=/usr/local/bin/os-shell' "${STAGING_DIR}/etc/systemd/system/os-session.service"; then
        echo "Error: os-session.service ExecStart mismatch." >&2
        exit 1
    fi
fi

if command -v python3 >/dev/null 2>&1; then
    echo "[VERIFY] Checking relative Markdown links in documentation..."
    python3 - "${ROOT_DIR}" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
files = [root / "README.md", root / "CHANGELOG.md"] + sorted((root / "docs").rglob("*.md"))
broken = []
pat = re.compile(r'\[[^\]]+\]\(([^)#]+)(?:#[^)]*)?\)')
for f in files:
    if not f.exists():
        continue
    text = f.read_text(encoding="utf-8", errors="replace")
    for m in pat.finditer(text):
        target = m.group(1).strip()
        if re.match(r'^(https?|mailto|file):', target):
            continue
        if not (f.parent / target).exists():
            broken.append(f"{f.relative_to(root)} -> {target}")
if broken:
    print("Broken relative Markdown links:", *broken, sep="\n  ", file=sys.stderr)
    sys.exit(1)
PY
fi

echo "[VERIFY] Release-readiness verification PASSED."
