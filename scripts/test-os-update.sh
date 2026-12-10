#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "${EUID}" -eq 0 ]]; then
    echo "[TEST-OS-UPDATE] Run as an unprivileged user; skipping dirty-tree safety test."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT
WORKTREE="${TMP}/worktree"

git init --initial-branch=main "${WORKTREE}" >/dev/null
git -C "${WORKTREE}" config user.name "Update Test"
git -C "${WORKTREE}" config user.email "update-test@example.invalid"
printf 'original\n' > "${WORKTREE}/tracked.txt"
git -C "${WORKTREE}" add tracked.txt
git -C "${WORKTREE}" commit -m "Initial test source" >/dev/null

BEFORE_COMMIT="$(git -C "${WORKTREE}" rev-parse HEAD)"
printf 'user work must survive\n' > "${WORKTREE}/tracked.txt"
if OUTPUT="$(cd "${WORKTREE}" && "${ROOT_DIR}/scripts/os-update.sh" 2>&1)"; then
    echo "FAIL: os-update accepted a dirty working tree." >&2
    exit 1
fi

if [[ "${OUTPUT}" != *"refusing to update"* ]]; then
    echo "FAIL: dirty working tree was rejected without a clear explanation." >&2
    printf '%s\n' "${OUTPUT}" >&2
    exit 1
fi
if [[ "$(git -C "${WORKTREE}" rev-parse HEAD)" != "${BEFORE_COMMIT}" ]]; then
    echo "FAIL: dirty-tree rejection changed the local commit." >&2
    exit 1
fi
if [[ "$(cat "${WORKTREE}/tracked.txt")" != "user work must survive" ]]; then
    echo "FAIL: dirty-tree rejection changed user content." >&2
    exit 1
fi

echo "[TEST-OS-UPDATE] Dirty working tree is rejected without modifying user work."
