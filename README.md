# Project OS (`os-2`)

Custom Linux-based graphical operating system environment built in **C++20**, **Qt 6 Quick / QML**, **CMake**, **Linux PAM**, and **DRM/KMS (`eglfs_kms`)**.

**Boot Renderer (`os-boot-renderer` / Plymouth) → Login Screen (PAM) → Desktop & Lock Screen**

## Documentation

Start at the **[Engineering Documentation Home Page](docs/README.md)**:

- **[Project Overview](docs/overview.md)** — Vision, capabilities, implementation status, platform support, glossary
- **[System Architecture](docs/architecture.md)** — Supervisor/greeter/desktop model, DRM/KMS lifecycle, diagrams
- **[Design Specifications](docs/design-specifications.md)** — Boot, Login, Lock Screen, Control Bars, Launcher, Search, Island, Apps
- **[Technical Reference](docs/technical-reference.md)** — C++ modules, QML APIs, configs, `os-session.service`, paths
- **[Developer Guide](docs/developer-guide.md)** — Build, test, install, debugging, coding & documentation rules
- **[System Operations](docs/operations.md)** — Boot handover, OTA updates, automatic reboot, recovery
- **[Security Documentation](docs/security.md)** — PAM, privilege separation, sudoers, update integrity
- **[Testing & QA](docs/testing.md)** — Automated CTest suite and manual verification matrix
- **[Architecture Decision Records](docs/adr/README.md)** — Key architectural decisions (`ADR-0001`–`ADR-0005`)
- **[Changelog](CHANGELOG.md)** & **[Release Notes](docs/release-notes.md)**
- **[End-User Guide](docs/user-guide.md)** — Everyday usage guide

## Quick Start (Ubuntu Server 24.04.5 LTS)

```bash
cd ~/os-2 && git pull origin main
./scripts/build.sh
ctest --test-dir build --output-on-failure
sudo ./scripts/install.sh
sudo systemctl restart os-session.service
```
