# Security Policy

Project OS is experimental software. Do not assume it is suitable for production, safety-critical, or sensitive workloads.

## Reporting a vulnerability

**Please do not disclose exploitable vulnerabilities in public issues or pull requests.**

Use GitHub's private vulnerability reporting feature for this repository if it is enabled. If private reporting is unavailable, contact the repository maintainer privately through GitHub before sharing technical details. Include:

- A concise description and potential impact.
- Affected commit, version, component, or configuration.
- Reproduction steps or a proof of concept that does not harm systems or expose data.
- Any suggested mitigation.

Please allow reasonable time for investigation and a fix before public disclosure. Do not include passwords, tokens, personal data, or unrelated system information in a report.

## Security scope

Areas of particular interest include:

- Login, PAM integration, session lifecycle, and privilege boundaries.
- Root supervisor IPC and authentication handling.
- DRM, TTY, and input-device ownership transitions.
- Face-unlock enrollment, templates, liveness checks, and fallback behavior.
- Update download, integrity verification, installation, rollback, and reboot.
- Shell commands, file access, and application launch boundaries.

## Current limitations

Project OS is under active development. Security documentation describes intended and implemented controls, but it is not a security certification or independent audit. Some features still require verification on physical hardware. Review [docs/security.md](docs/security.md) for the current architecture and known limitations.

## Supported versions

Security fixes are generally targeted at the latest development branch. Older commits and experimental builds may not receive fixes.
