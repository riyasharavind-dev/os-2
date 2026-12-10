# G. Security Documentation

> **Policy**: Never document passwords, tokens, private keys, API keys, or other secrets in repository documentation or source code.

---

## 1. Authentication Architecture (`Implemented`)

- **Linux PAM (`os_auth`)**: `PamAuthenticator` authenticates against `/etc/pam.d/os-login` (`pam_unix.so`, `pam_nologin.so`, `pam_limits.so`, `pam_env.so`).
- **Password Handling**: Passwords are transmitted in memory over private anonymous `AF_UNIX` `SOCK_STREAM` socketpairs (`sv` for login, `deskSv` for Lock Screen unlock) between the UI child and the root supervisor. Passwords are never logged or persisted to disk.
- **Account Filtering (`UserAccounts`)**: Excludes system/service accounts (`uid < 1000`), `nobody` (`65534`), and non-login shells (`/nologin`, `/false`).

---

## 2. Privilege Separation & Root Operations (`Implemented`)

- **Root Supervisor**: Only the non-Qt supervisor process holds `root` privileges to perform PAM authentication, `chown` on `/dev/dri/card0`, `/dev/tty1`, and `/dev/input/event*`, and session teardown.
- **Non-Root Desktop**: `SessionManager::applyChildProcessCredentials()` drops privileges (`initgroups`, `setgid`, `setuid`) before exec/running `--desktop`.
- **Scoped Sudoers**:
  - `/etc/sudoers.d/os-update`: `%sudo ALL=(root) NOPASSWD: /usr/local/bin/os-apply-update`
  - `/etc/sudoers.d/os-power`: `%sudo ALL=(root) NOPASSWD: /usr/bin/systemctl reboot, /usr/bin/systemctl poweroff, /usr/bin/systemctl suspend` (and `/bin/systemctl` equivalents).

---

## 4. Face Unlock & Biometric Security (`Implemented` — `Needs Verification` on physical webcam)

### Trust Boundaries & PAM Integration
- **Local-Only Processing**: Face detection, temporal liveness checks, and cosine-similarity template matching run entirely in C++ (`BiometricAuthManager`) via Linux V4L2 (`/dev/video*`). No raw photographs are saved and no cloud services are used.
- **No QML Auth Bypass**: QML never decides unlock success. When `BiometricAuthManager` matches a face, `ShellController::completeBiometricUnlock()` sends `\x01BIO:<username>` over the `--auth-fd` `AF_UNIX` socket to the root supervisor.
- **Root Supervisor Verification**: The supervisor verifies:
  1. The requested user matches the active session owner.
  2. `~/.local/share/os-biometrics/<user>.tmpl` exists, is owned by `user.uid`, and has `0600` (`(st_mode & 077) == 0`) permissions.
  3. `PamAuthenticator::verifyAccount()` (`pam_acct_mgmt`) confirms the Linux account is valid and not locked or expired.

### Template Protection & Failed-Attempt Protection
- **Template Storage**: Normalized 256-float descriptors (`OSBIO1`) with SHA-256 integrity digest stored in `~/.local/share/os-biometrics/<user>.tmpl` (`0600` file inside `0700` directory).
- **Rate Limiting**: 5 consecutive failed Face Unlock attempts trigger a 30-second biometric lockout and force password fallback.
- **Camera Privacy**: Camera capture starts only on explicit enrollment or lock-screen authentication and stops immediately (`VIDIOC_STREAMOFF` + `munmap` + `close`) on success, failure, cancellation, or timeout.

### Biometric Security Limitations
- Standard RGB webcams lack IR/depth sensing; liveness verification uses multi-frame temporal motion checks and is explicitly labeled `Basic Local Biometric (Standard RGB)` rather than high-security 3D IR anti-spoofing.
- Physical privacy shutters cannot be distinguished from disconnected/black frames at the hardware level on standard V4L2 webcams; the OS reports camera unavailability with clear user guidance and never attempts to override hardware shutters.

## 3. Update Integrity & Security Boundaries

- **Implemented**:
  - Expected commit SHA verification (`--expected-commit`; environment fallback for direct helper use) and `git fsck --connectivity-only` before building.
  - `os-update` checks the source tree as the logged-in user, refuses tracked/untracked local changes and divergent commits, and allows only a fast-forward from the update service's configured remote/branch. Privileged build/deployment remains in the existing update helper; the graphical shell is never elevated.
  - Pre-install build + `ctest` + ELF header verification before modifying `/usr/local/bin/`.
  - Pre-install backup and `ERR`-trap restoration on install failure.
  - Post-boot `OS_BUILD_COMMIT` verification against `/var/lib/os-update/pending-verification`.
- **Known Limitations**:
  - Update transport currently pulls from HTTPS GitHub `main` (`git` / GitHub API) without detached GPG/cosign signature verification (`Planned`).
  - `--desktop` runs under the authenticated user's UID, so any `%sudo` user can invoke `os-apply-update` or `systemctl reboot/poweroff/suspend` without an interactive password prompt via the installed sudoers rules.
