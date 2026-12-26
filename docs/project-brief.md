# Project OS — Project Brief

## One-sentence description

Project OS is an experimental Linux-based graphical operating-system environment that builds an integrated boot-to-desktop experience around a custom Qt/C++ shell running directly on Linux DRM/KMS, rather than depending on a conventional X11/Wayland desktop stack.

## The problem and motivation

A conventional Linux desktop commonly combines a display server, desktop environment, login manager, window manager, settings tools, and distribution services from separate projects. Project OS explores how much of the graphical operating-system experience can be designed and integrated as one coherent system, with explicit ownership of the boot, authentication, session, desktop, and update lifecycle.

This is an architectural and systems-engineering project, not merely a desktop theme or a collection of QML screens.

## What is being built

The current repository contains:

- An early-boot DRM/KMS renderer and Plymouth fallback.
- A systemd-managed session service and root supervisor.
- A PAM-backed greeter/login path and privilege-separated desktop session.
- A Qt 6 Quick/QML desktop shell, lock screen, launcher, search, control center, and notifications.
- Native system applications and services, including file management, browser, photos, system monitoring, audio, and device integrations.
- An update workflow with package verification, health checks, and rollback tooling.

The implementation and verification status of each capability is documented in [Project Overview](overview.md), [Testing & QA](testing.md), and [CHANGELOG.md](../CHANGELOG.md). Do not describe an item marked Needs Verification as production-ready.

## Technical approach

- **Language and UI:** C++20 with Qt 6 Quick/QML.
- **Display path:** Linux DRM/KMS with the Qt `eglfs_kms` platform integration.
- **Authentication:** Linux PAM.
- **Session lifecycle:** systemd and a dedicated supervisor/greeter/desktop process model.
- **Build and validation:** CMake, Ninja, CTest, and GitHub Actions CI.

A key design constraint is avoiding X11, Wayland, and prebuilt desktop environments. The shell owns the graphical session on the supported DRM/KMS path. The root supervisor handles privileged session operations; the desktop is intended to run under the authenticated user.

## What is technically challenging

1. Taking responsibility for the display and input lifecycle without relying on a conventional desktop compositor stack.
2. Managing the handover between early boot graphics, login, and the authenticated desktop.
3. Keeping privileged authentication/session operations separate from the unprivileged desktop process.
4. Integrating Linux facilities such as PAM, systemd, audio, networking, storage, and device telemetry into a cohesive UI.
5. Designing update installation and recovery paths that account for failed builds, failed tests, and interrupted updates.
6. Testing across virtualized graphics devices and real hardware while clearly reporting what has and has not been verified.

## Current maturity and limitations

Project OS is experimental and under active development. It uses the Linux kernel and a Linux user-space foundation; it is not an independently developed kernel. The documented baseline is Ubuntu Server 24.04.x LTS on x86_64. VirtualBox is the primary documented development/test environment. Hardware support and runtime behavior require further validation.

It should not be represented as production-ready, security-certified, broadly hardware-compatible, or a replacement for the Linux kernel or distribution package manager.

## Next milestones

1. Reproducible clean builds and test runs on the supported Linux baseline.
2. Repeatable boot, login, lock, logout, shutdown, and update-recovery validation.
3. Hardware compatibility matrix and real-device testing.
4. Better update signing, release provenance, and dependency/license inventory.
5. Stable application integration interfaces and developer documentation.
6. Longer-term research into broader device support and independent kernel-level work.

See [ROADMAP.md](../ROADMAP.md) for the living roadmap.

## Suggested short explanation for an application or project showcase

> I am developing Project OS, an experimental Linux-based graphical operating-system environment. Instead of building another desktop theme on top of a prebuilt desktop environment, I am working on the system integration itself: an early-boot graphics path, a PAM-backed login flow, a privilege-separated session supervisor, and a Qt/C++ desktop shell running directly through Linux DRM/KMS. The repository also includes native system tools and an update/recovery pipeline. The project is currently Linux-based and experimental; my immediate focus is reproducible builds, session reliability, hardware validation, and safer releases.

Customize this statement with your own role, dates, commits, demonstrated features, and test evidence. Do not claim team size, user adoption, production use, or hardware validation unless you can substantiate it.

## Evidence to prepare for a public showcase

- A short, unedited recording of a real boot-to-desktop session.
- Screenshots captured from the running build, with commit/version identified.
- A clean build log and CTest result from the supported Ubuntu environment.
- A VM/hardware compatibility table with exact tested configurations.
- A short architecture diagram showing the supervisor, greeter, desktop, and DRM/KMS path.
- A small set of meaningful commits or pull requests explaining major engineering decisions.
- A known-limitations list and a roadmap with completed/in-progress/planned status.
