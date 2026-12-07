#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build"

# Ensure CMake AUTORCC always picks up updated QML files inside .qrc
touch "${ROOT_DIR}/src/shell/shell.qrc" "${ROOT_DIR}/src/probe/probe.qrc"

cmake -S "${ROOT_DIR}" -B "${BUILD_DIR}" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "${BUILD_DIR}" --parallel

echo ""
echo "Build complete:"
echo "  Probe: ${BUILD_DIR}/src/probe/os-display-probe"
echo "  Shell: ${BUILD_DIR}/src/shell/os-shell"
