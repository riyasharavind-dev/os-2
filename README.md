# Project OS

**A Linux-based desktop operating system environment built from the boot path up.**

Project OS is an experimental, independently designed graphical OS environment built with **C++20, Qt 6 Quick/QML, Linux DRM/KMS, PAM, and systemd**. It is designed to own the graphical experience from early boot and login through the desktop session, native system tools, settings, and system updates — without relying on X11, Wayland, or a prebuilt desktop environment.

> **Project status:** Experimental development. The current system uses the Linux kernel and a Linux user-space foundation. It is not a new kernel, a production-ready general-purpose distribution, or a certified secure operating system. Runtime and hardware support vary; see the verification status in the documentation.

## What makes it different

- **Direct graphical stack:** Qt Quick runs through the DRM/KMS `eglfs_kms` platform path rather than an X11/Wayland desktop session.
- **Owned boot-to-desktop flow:** A dedicated early-boot renderer, login/greeter, session supervisor, lock screen, and desktop shell form one integrated experience.
- **Privilege separation:** A root session supervisor coordinates authentication and device/session setup while the desktop runs as the authenticated user.
- **Native desktop experience:** The project includes a desktop shell, application launcher, search, control center, notifications, settings, and native system applications.
- **System integration:** Linux services and interfaces provide authentication, audio, networking, battery, storage, and device information where supported.
- **Update and recovery work:** The repository includes an update pipeline with package verification, health checks, and rollback mechanisms; see the operations and security documents for limitations and verification status.

## Technology

| Area | Technologies |
| --- | --- |
| Core implementation | C++20 |
| Desktop UI | Qt 6 Quick, QML, JavaScript |
| Display | Linux DRM/KMS, Mesa EGL/GBM, `eglfs_kms` |
| Authentication | Linux PAM |
| Session and services | systemd, POSIX/Linux interfaces |
| Build and tests | CMake, Ninja, CTest |
| Target baseline | Ubuntu Server 24.04.x LTS, x86_64 |

## Current system components

The repository contains code for:

- Early-boot DRM/KMS renderer and Plymouth fallback.
- Privilege-separated login/session supervision and graphical greeter.
- Desktop shell, lock screen, launcher, search, control center, notification center, and dynamic island.
- Settings and system configuration.
- File manager, browser, photos application, and system monitor.
- System audio and device/service integrations.
- Update verification, health checking, and rollback tooling.

This list describes repository components, not a claim that every feature works on every device. Consult the [Project Overview](docs/overview.md) and [Testing & QA](docs/testing.md) for implementation labels and verification status.

## Architecture at a glance

```text
Linux kernel
    |
DRM/KMS display + input
    |
Early boot renderer / Plymouth
    |
systemd session service
    |
Root session supervisor
    +---- Login greeter (PAM)
    |
Authenticated, unprivileged desktop session
    |
Qt Quick / QML shell + native applications
```

The architecture and trust boundaries are documented in [System Architecture](docs/architecture.md).

## Screenshots and demonstrations

A screenshot gallery and demonstration video will be added after capturing them from a reproducible, running build. No mockups are presented as proof of current runtime behavior.

## Getting started

The supported development baseline is Ubuntu Server 24.04.x LTS on x86_64. A Linux VM is the documented starting point. Windows can be used as a source-editing host, but Windows is not a supported runtime target.

1. Read the [Developer Guide](docs/developer-guide.md) and install its listed dependencies.
2. Clone the repository on the Linux build environment.
3. Build and run the test suite:

```bash
git clone https://github.com/riyasharavind-dev/os-2.git
cd os-2
./scripts/build.sh
ctest --test-dir build --output-on-failure
```

Installation changes system files and services. Review [System Operations](docs/operations.md) and the install script before installing on a machine. Prefer a disposable VM until the system has been validated for your hardware.

## Documentation

Start at the [Engineering Documentation Index](docs/README.md).

| Document | What it covers |
| --- | --- |
| [Project Overview](docs/overview.md) | Vision, scope, capabilities, status, supported platform |
| [System Architecture](docs/architecture.md) | Process model, privilege separation, IPC, display lifecycle |
| [Design Specifications](docs/design-specifications.md) | Desktop, login, lock screen, launcher, controls, applications |
| [Technical Reference](docs/technical-reference.md) | Source modules, APIs, configuration, dependencies |
| [Developer Guide](docs/developer-guide.md) | Environment, build, tests, debugging, conventions |
| [System Operations](docs/operations.md) | Boot, installation, updates, recovery |
| [Security Documentation](docs/security.md) | Authentication, privilege boundaries, update security, caveats |
| [Testing & QA](docs/testing.md) | Automated tests and manual verification |
| [End-User Guide](docs/user-guide.md) | Using the current desktop environment |
| [Roadmap](ROADMAP.md) | Planned direction and research areas |
| [Changelog](CHANGELOG.md) | Development history |

## Contributing

Contributions and technical discussion are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Use the issue templates for reproducible bugs and feature proposals.

Security vulnerabilities should be reported privately as described in [SECURITY.md](SECURITY.md), not in public issues.

## Project scope and roadmap

The near-term focus is reliability, reproducible builds, honest hardware compatibility reporting, update safety, and real-world validation. Longer-term research may explore application APIs, wider device support, and kernel-level work.

The current project is Linux-based. Independent kernel development, mobile support, and a complete application distribution ecosystem are future research directions, not present capabilities. See [ROADMAP.md](ROADMAP.md).

## License

Project OS is licensed under the **GNU General Public License v3.0 only (GPL-3.0-only)**. See [LICENSE](LICENSE).

Third-party dependencies and assets may be distributed under their own licenses; review their notices before redistribution.
