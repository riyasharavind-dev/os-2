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

## 3. Update Integrity & Security Boundaries

- **Implemented**:
  - Expected commit SHA verification (`OS_UPDATE_EXPECTED_COMMIT`) and `git fsck --connectivity-only` before building.
  - Pre-install build + `ctest` + ELF header verification before modifying `/usr/local/bin/`.
  - Pre-install backup and `ERR`-trap restoration on install failure.
  - Post-boot `OS_BUILD_COMMIT` verification against `/var/lib/os-update/pending-verification`.
- **Known Limitations**:
  - Update transport currently pulls from HTTPS GitHub `main` (`git` / GitHub API) without detached GPG/cosign signature verification (`Planned`).
  - `--desktop` runs under the authenticated user's UID, so any `%sudo` user can invoke `os-apply-update` or `systemctl reboot/poweroff/suspend` without an interactive password prompt via the installed sudoers rules.
