# Build and Test Instructions (Ubuntu Server 24.04.5 LTS)

## 1. Install Build Dependencies

```bash
sudo apt update
sudo apt install -y \
  build-essential cmake ninja-build pkg-config git \
  qt6-base-dev qt6-declarative-dev \
  qml6-module-qtquick qml6-module-qtquick-controls \
  qml6-module-qtquick-window libqt6opengl6-dev \
  libdrm-dev libgbm-dev libegl1-mesa-dev libgles2-mesa-dev \
  libinput-dev libudev-dev libpam0g-dev
```

## 2. Clone and Build

```bash
git clone https://github.com/riyasharavind-dev/os-2.git
cd os-2
chmod +x scripts/build.sh
./scripts/build.sh
```

## 3. Phase 0: Verify Display & Input on VT1

Run the probe from the VM console (VT1) as root (or a user in `video` + `input` + `render` groups):

```bash
sudo QT_QPA_PLATFORM=eglfs QT_QPA_EGLFS_INTEGRATION=eglfs_kms \
  ./build/src/probe/os-display-probe
```

Verify:
- DRM driver (`vmwgfx`), connector, and resolution print cleanly.
- Keyboard key presses and mouse movement update on screen.
- Press `Esc` or `Q` to exit.

> If `eglfs_kms` fails on VirtualBox `vmsvga` with `accelerate3d=off`, capture the full console/journal output before changing any VirtualBox settings or selecting a fallback.

## 4. Test `os-shell` Locally (Without Overwriting Ubuntu)

Install PAM config temporarily or test with installed configs:

```bash
sudo cp config/pam/os-login /etc/pam.d/os-login
sudo OS_CONF_PATH="$(pwd)/config/os.conf" \
     OS_DESKTOP_CONF_PATH="$(pwd)/config/desktop.conf" \
     ./build/src/shell/os-shell
```

Verify:
1. Boot screen appears briefly and transitions to the Login screen.
2. Invalid credentials show an authentication error.
3. Valid Linux credentials (`os` + password) transition to the wallpaper-only desktop.
