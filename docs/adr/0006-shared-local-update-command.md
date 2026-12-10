# ADR-0006: Shared Local Update Command and Explicit Restart

- **Status**: Accepted
- **Date**: 2026-12-10
- **Related Components**: `scripts/os-update.sh`, `scripts/apply-update.sh`, `src/shell/UpdateChecker.cpp`, `qml/apps/SettingsWindow.qml`

## Context

Developers need a terminal command to advance a local source checkout and install the matching OS build without losing uncommitted work. Settings already has an update flow backed by `os-apply-update`; implementing a second updater would duplicate source validation, CMake build/test, deployment, and rollback behavior. Restarting automatically is unsuitable for an interactive developer terminal and conflicts with a visible restart action in Settings.

## Decision

- Install `os-update` as an unprivileged preflight command. It reads the repository URL and target branch from the installed `os-apply-update` configuration, requires a clean checkout tracking that branch, fetches and permits only a fast-forward, then passes the exact commit SHA to `os-apply-update`.
- Keep `os-apply-update` as the sole privileged build/deployment backend for both Settings and the terminal. It verifies the fetched commit against the expected SHA before building and retains the existing test, snapshot, deployment, health-check, and rollback lifecycle.
- Never run the graphical shell as root. The command invokes only the existing updater helper through non-interactive `sudo`.
- Report restart requirements without triggering a reboot. Settings provides **Restart Now**; the terminal tells the developer to restart explicitly.
- Do not automatically revert the developer checkout after a failed build or install. The installed OS is preserved or restored by the transactional updater; the source branch remains at its fast-forwarded commit for inspection.

## Consequences

- **Positive**: Settings and the terminal share one deployment backend; dirty and divergent source work is protected; exact commit identity is checked across source and deployment; failed deployments retain rollback capability.
- **Negative**: `os-update` requires an installed updater helper and its existing sudoers setup. A failed build can leave the clean source checkout ahead of the installed OS; the command reports this and does not perform a potentially destructive source reset.
- **Limitations**: Update sources are validated by Git commit identity, repository integrity checks, required-file checks, full build/tests, and installed-binary checks. This workflow does not add cryptographic commit-signature verification.
