# Contributing to Project OS

Thank you for your interest in contributing to Project OS.

Project OS is an experimental Linux-based graphical operating-system environment. Contributions are welcome, but changes must preserve the project's architectural boundaries and must be honest about implementation and verification status.

## Before starting

1. Read the [project overview](docs/overview.md) and [system architecture](docs/architecture.md).
2. Read the [developer guide](docs/developer-guide.md) and [security documentation](docs/security.md).
3. Search existing issues and pull requests before proposing duplicate work.
4. For substantial changes, open an issue first to discuss scope and design.

## Development environment

The supported development and runtime baseline is Ubuntu Server 24.04.x LTS on x86_64. The documented test environment is an Ubuntu virtual machine using VirtualBox. Windows may be used as a source-editing host, but it is not a supported runtime or build target.

Install the dependencies listed in the Developer Guide, then use:

```bash
./scripts/build.sh
ctest --test-dir build --output-on-failure
```

Do not claim a change is verified on physical hardware unless it has actually been tested there.

## Contribution rules

- Keep pull requests focused. Avoid unrelated refactors or formatting churn.
- Preserve the existing C++20, Qt 6/QML, CMake and module boundaries unless a design change has been discussed.
- Do not introduce X11, Wayland, or a prebuilt desktop environment as a shortcut; the current architecture intentionally uses the Linux DRM/KMS path.
- Never run the graphical shell or desktop application with unnecessary root privileges.
- Do not commit credentials, access tokens, private keys, personal data, or machine-specific secrets.
- Add or update tests for behavior changes where practical.
- Update the relevant documentation and `CHANGELOG.md` for meaningful changes.
- Mark features accurately as Implemented, Partially Implemented, Planned, Not Implemented, Deprecated, or Needs Verification.
- Keep commits and pull requests small enough to review.

## Pull requests

A pull request should explain:

- What problem it solves.
- What changed and why.
- Which modules, services, or user-facing flows are affected.
- How it was built and tested, including anything not tested.
- Whether documentation, configuration, migration, or security implications exist.

Include screenshots or logs only when they are useful and do not expose private information.

## Licensing

By contributing, you agree that your contributions are submitted under the repository's **GNU General Public License v3.0 (GPL-3.0-only)**. You retain copyright in your contributions while granting the rights required by that license.

## Questions

For questions about scope or design, open a GitHub issue using the appropriate template.
