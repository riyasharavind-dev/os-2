#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "os-update: $*" >&2
    exit 1
}

if [[ "${EUID}" -eq 0 ]]; then
    fail "run this command as your regular user so it can check your source tree safely."
fi

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null)" ||
    fail "run this command from inside a Git working tree."

BRANCH="$(git -C "${ROOT_DIR}" branch --show-current)"
[[ -n "${BRANCH}" ]] || fail "detached HEAD is not supported; check out the configured update branch."

STATUS="$(git -C "${ROOT_DIR}" status --porcelain --untracked-files=all)"
if [[ -n "${STATUS}" ]]; then
    printf 'os-update: refusing to update because the working tree has local changes:\n%s\n' "${STATUS}" >&2
    echo "Commit or safely move those changes, then retry. Nothing was fetched, merged, or installed." >&2
    exit 1
fi

UPDATE_HELPER="/usr/local/bin/os-apply-update"
if [[ ! -x "${UPDATE_HELPER}" ]]; then
    fail "the update service is not installed; first run 'sudo ${ROOT_DIR}/scripts/install.sh'."
fi

CONFIG_OUTPUT="$("${UPDATE_HELPER}" --print-config)" ||
    fail "could not read the configured update repository and branch."
mapfile -t UPDATE_CONFIG <<< "${CONFIG_OUTPUT}"
if [[ "${#UPDATE_CONFIG[@]}" -ne 2 ]]; then
    fail "the installed update service returned an invalid repository configuration."
fi
REPO_URL="${UPDATE_CONFIG[0]}"
TARGET_BRANCH="${UPDATE_CONFIG[1]}"

UPSTREAM_REMOTE="$(git -C "${ROOT_DIR}" config --get "branch.${BRANCH}.remote" || true)"
UPSTREAM_MERGE="$(git -C "${ROOT_DIR}" config --get "branch.${BRANCH}.merge" || true)"
[[ -n "${UPSTREAM_REMOTE}" && "${UPSTREAM_REMOTE}" != "." ]] ||
    fail "branch '${BRANCH}' has no configured remote upstream."
[[ "${UPSTREAM_MERGE}" == "refs/heads/${TARGET_BRANCH}" ]] ||
    fail "branch '${BRANCH}' does not track the update service's configured branch '${TARGET_BRANCH}'."

CONFIGURED_REMOTE_URL="$(git -C "${ROOT_DIR}" remote get-url "${UPSTREAM_REMOTE}" 2>/dev/null)" ||
    fail "configured Git remote '${UPSTREAM_REMOTE}' is unavailable."
[[ "${CONFIGURED_REMOTE_URL}" == "${REPO_URL}" ]] ||
    fail "remote '${UPSTREAM_REMOTE}' does not match the repository configured by the OS update service."

command -v sudo >/dev/null 2>&1 || fail "'sudo' is required to deploy the verified update."
PRIVILEGED_CONFIG="$(sudo -n "${UPDATE_HELPER}" --print-config 2>/dev/null)" ||
    fail "non-interactive permission to use the shared update service is unavailable; run 'sudo ${ROOT_DIR}/scripts/install.sh' once."
[[ "${PRIVILEGED_CONFIG}" == "${CONFIG_OUTPUT}" ]] ||
    fail "the privileged update service configuration differs from the local preflight configuration."

CURRENT_COMMIT="$(git -C "${ROOT_DIR}" rev-parse --verify HEAD)" ||
    fail "could not determine the current source commit."
echo "os-update: branch ${BRANCH}, current commit ${CURRENT_COMMIT}."

git -C "${ROOT_DIR}" fetch "${UPSTREAM_REMOTE}" "refs/heads/${TARGET_BRANCH}" ||
    fail "fetch failed; local source and installed OS were not changed."
FETCHED_COMMIT="$(git -C "${ROOT_DIR}" rev-parse --verify 'FETCH_HEAD^{commit}')" ||
    fail "the fetched update did not resolve to a commit."

REVISION_COUNTS="$(git -C "${ROOT_DIR}" rev-list --left-right --count "${CURRENT_COMMIT}...${FETCHED_COMMIT}")" ||
    fail "could not compare the local and fetched commits."
read -r AHEAD_COUNT BEHIND_COUNT <<< "${REVISION_COUNTS}"
if [[ ! "${AHEAD_COUNT}" =~ ^[0-9]+$ || ! "${BEHIND_COUNT}" =~ ^[0-9]+$ ]]; then
    fail "Git returned invalid ahead/behind counts; no source merge or OS installation was attempted."
fi
if [[ "${AHEAD_COUNT}" -ne 0 ]]; then
    fail "local branch contains commits not present on the configured remote; refusing to overwrite or integrate divergent work."
fi

if [[ "${BEHIND_COUNT}" -gt 0 ]]; then
    git -C "${ROOT_DIR}" merge --ff-only "${FETCHED_COMMIT}" ||
        fail "source update was not a fast-forward; local source was left unchanged."
fi

TARGET_COMMIT="$(git -C "${ROOT_DIR}" rev-parse --verify HEAD)"
INSTALLED_COMMIT=""
if [[ -r /var/lib/os-update/installed-commit ]]; then
    INSTALLED_COMMIT="$(tr -d '[:space:]' < /var/lib/os-update/installed-commit)"
fi
if [[ -n "${INSTALLED_COMMIT}" &&
      ( "${INSTALLED_COMMIT}" == "${TARGET_COMMIT}" ||
        "${TARGET_COMMIT}" == "${INSTALLED_COMMIT}"* ) ]]; then
    echo "os-update: source and installed OS are already current at ${TARGET_COMMIT}."
    exit 0
fi

echo "os-update: building, testing, and installing commit ${TARGET_COMMIT} using the shared update service."
if ! sudo -n "${UPDATE_HELPER}" --source-build --expected-commit "${TARGET_COMMIT}"; then
    echo "os-update: failed. Inspect /var/log/os-update.log for the build, deployment, and rollback status; manual recovery may be required if rollback failed." >&2
    exit 1
fi

if [[ -r /var/lib/os-update/pending-verification ]] &&
   grep -q '^REBOOT_REQUIRED=1$' /var/lib/os-update/pending-verification; then
    echo "os-update: update installed successfully. A restart is required; run 'sudo systemctl reboot' when ready."
else
    echo "os-update: update installed successfully. No restart is currently required."
fi
