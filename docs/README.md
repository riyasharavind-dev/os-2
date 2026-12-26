# Project OS Engineering Documentation

Welcome to the official engineering and user documentation for **Project OS** (`os-2`), a custom Linux-based operating system shell and boot-to-desktop environment built in **C++20**, **Qt 6 Quick / QML**, **CMake**, **Linux PAM**, and **DRM/KMS (`eglfs_kms`)**.

> **Documentation Standard**: Every document uses explicit implementation-status labels (`Implemented`, `Partially Implemented`, `Planned`, `Deprecated`, `Not Implemented`, `Needs Verification`) grounded in the repository source code. Runtime behavior that has not been verified on the target Linux VM is explicitly marked `Needs Verification`.

---

## Documentation Map

### Architecture & Design
| Category | Document | Description |
| --- | --- | --- |
| **A. Project Overview** | [overview.md](overview.md) | Vision, goals, non-goals, current status, capabilities, platform support, tech stack, glossary |
| **B. System Architecture** | [architecture.md](architecture.md) | Process model, privilege separation, module dependencies, IPC, DRM/KMS lifecycle, diagrams |
| **C. Design Specifications** | [design-specifications.md](design-specifications.md) | Boot, Login, Lock Screen, Desktop, Control Bars, Launcher, Search, Island, Notifications, Apps |
| **I. Architecture Decisions** | [adr/README.md](adr/README.md) | Architecture Decision Records (ADRs) documenting key design choices and trade-offs |

### Engineering & Reference
| Category | Document | Description |
| --- | --- | --- |
| **D. Technical Reference** | [technical-reference.md](technical-reference.md) | Source tree, C++ modules, QML APIs, config files, `os-session.service`, PAM, paths, dependencies |
| **E. Developer Guide** | [developer-guide.md](developer-guide.md) | Environment setup, build/test/install, debugging, coding conventions, mandatory doc-sync workflow |
| **G. Security** | [security.md](security.md) | PAM authentication, privilege separation, sudoers boundaries, Lock Screen IPC, update integrity |
| **H. Testing & QA** | [testing.md](testing.md) | Testing strategy, unit tests, integration/boot/update test procedures, verification status |

### Operations, Releases & End Users
| Category | Document | Description |
| --- | --- | --- |
| **F. System Operations** | [operations.md](operations.md) | Boot sequence, initramfs, DRM handover, session lifecycle, OTA updates, reboot & recovery |
| **J. Release Management** | [release-notes.md](release-notes.md) & [CHANGELOG.md](../CHANGELOG.md) | Release notes, version history, compatibility, breaking changes, migration notes |
| **K. End-User Guide** | [user-guide.md](user-guide.md) | Practical guide for login, desktop, launcher, search, settings, lock screen, updates, and power |

---

### Project Presentation

| Document | Description |
| --- | --- |
| [Project Brief](project-brief.md) | Concise explanation of the project's motivation, architecture, engineering challenges, maturity, and showcase evidence |
| [Public Roadmap](../ROADMAP.md) | Near-term milestones and longer-term research direction |
| [Contribution Guide](../CONTRIBUTING.md) | How to propose, implement, test, and document changes |
| [Security Policy](../SECURITY.md) | Private vulnerability reporting guidance |
| [Support Guide](../SUPPORT.md) | Where to ask questions and report issues |

## Quick Entry Points

- **New Developer**: Start with [Project Overview](overview.md) → [System Architecture](architecture.md) → [Developer Guide](developer-guide.md).
- **System Administrator / Tester**: See [System Operations](operations.md) and [Testing & QA](testing.md).
- **End User**: See the [End-User Guide](user-guide.md).
- **Legacy Quick-Start**: [build-and-test.md](build-and-test.md) is preserved as a concise VM quick-start pointer to the [Developer Guide](developer-guide.md) and [System Operations](operations.md).
