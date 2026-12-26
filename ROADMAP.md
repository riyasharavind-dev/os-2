# Project OS Roadmap

This roadmap describes project direction, not a promise that every item will ship. Scope and priorities may change as the system is developed and tested.

## Current foundation

The repository currently contains a Linux-based boot-to-desktop environment built around C++20, Qt 6 Quick/QML, Linux DRM/KMS, PAM, and systemd.

Implemented code and current verification caveats are tracked in [Project Overview](docs/overview.md), [Testing & QA](docs/testing.md), and [CHANGELOG.md](CHANGELOG.md). A feature marked Needs Verification must not be treated as fully validated.

## Near term — open-source and release readiness

- [ ] Complete public-facing project documentation and contribution workflow.
- [ ] Verify clean build and CTest workflow from a fresh Ubuntu 24.04 environment.
- [ ] Validate boot, login, lock, logout, shutdown, and update recovery paths in the supported VM.
- [ ] Add reproducible screenshots and a short demonstration captured from the actual running system.
- [ ] Publish a clearly scoped experimental release with installation, recovery, and known-limitations notes.
- [ ] Review dependency licensing, third-party notices, and software bill of materials.

## Next — platform reliability

- [ ] Improve hardware detection and report unsupported devices clearly.
- [ ] Expand automated tests for session lifecycle, services, settings, and update failure cases.
- [ ] Improve update signing, key rotation, and release provenance.
- [ ] Establish a documented compatibility matrix for tested hardware and virtual machines.
- [ ] Improve accessibility, localization, and keyboard navigation.

## Later — application and developer ecosystem

- [ ] Define stable application integration and desktop entry conventions.
- [ ] Design a documented SDK/API boundary for native applications.
- [ ] Explore package management and a trusted application distribution workflow.
- [ ] Add developer tooling, diagnostics, and extension points.

## Long-term research

- [ ] Explore cross-device services and mobile form factors.
- [ ] Research hardware enablement and platform portability.
- [ ] Evaluate independent kernel development as a separate research effort.

## Explicit scope today

Project OS currently uses the Linux kernel and a Linux user-space foundation. It is **not** an independently developed kernel or a complete replacement for the Linux distribution's package-management and driver ecosystem. Kernel development and mobile support are long-term research directions, not current capabilities.
