#include "os/display/DisplayManager.hpp"
#include "os/common/Logger.hpp"

#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <fstream>
#include <linux/kd.h>
#include <linux/vt.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <xf86drm.h>
#include <xf86drmMode.h>

namespace os::display {

namespace {

const char* connectorTypeName(uint32_t type) {
    switch (type) {
    case DRM_MODE_CONNECTOR_VGA: return "VGA";
    case DRM_MODE_CONNECTOR_DVII: return "DVI-I";
    case DRM_MODE_CONNECTOR_DVID: return "DVI-D";
    case DRM_MODE_CONNECTOR_DVIA: return "DVI-A";
    case DRM_MODE_CONNECTOR_DisplayPort: return "DP";
    case DRM_MODE_CONNECTOR_HDMIA: return "HDMI-A";
    case DRM_MODE_CONNECTOR_HDMIB: return "HDMI-B";
    case DRM_MODE_CONNECTOR_VIRTUAL: return "Virtual";
    case DRM_MODE_CONNECTOR_eDP: return "eDP";
    default: return "Unknown";
    }
}

const char* qtConnectorTypeName(uint32_t type) {
    switch (type) {
    case DRM_MODE_CONNECTOR_VGA: return "VGA";
    case DRM_MODE_CONNECTOR_DVII:
    case DRM_MODE_CONNECTOR_DVID:
    case DRM_MODE_CONNECTOR_DVIA: return "DVI";
    case DRM_MODE_CONNECTOR_DisplayPort: return "DP";
    case DRM_MODE_CONNECTOR_HDMIA:
    case DRM_MODE_CONNECTOR_HDMIB: return "HDMI";
    case DRM_MODE_CONNECTOR_VIRTUAL: return "Virtual";
    case DRM_MODE_CONNECTOR_eDP: return "eDP";
    default: return "Unknown";
    }
}

bool prepareKmsModeConfig(const DisplayConfig& cfg, std::string& outConfigPath) {
    if (cfg.preferredWidth <= 0 || cfg.preferredHeight <= 0) {
        return false;
    }

    int fd = open(cfg.drmDevice.c_str(), O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        common::Logger::warn("DisplayManager",
                             "Cannot open " + cfg.drmDevice + " for mode check; using default mode");
        return false;
    }

    drmModeResPtr res = drmModeGetResources(fd);
    if (!res) {
        close(fd);
        return false;
    }

    bool modeSupported = false;
    std::string libdrmName;
    std::string qtName;

    for (int i = 0; i < res->count_connectors; ++i) {
        drmModeConnectorPtr conn = drmModeGetConnector(fd, res->connectors[i]);
        if (!conn) {
            continue;
        }
        if (conn->connection == DRM_MODE_CONNECTED && conn->count_modes > 0) {
            libdrmName = std::string(connectorTypeName(conn->connector_type)) +
                         "-" + std::to_string(conn->connector_type_id);
            qtName = std::string(qtConnectorTypeName(conn->connector_type)) +
                     std::to_string(conn->connector_type_id);

            for (int m = 0; m < conn->count_modes; ++m) {
                if (conn->modes[m].hdisplay == cfg.preferredWidth &&
                    conn->modes[m].vdisplay == cfg.preferredHeight) {
                    modeSupported = true;
                    break;
                }
            }
            drmModeFreeConnector(conn);
            break;
        }
        drmModeFreeConnector(conn);
    }

    drmModeFreeResources(res);
    close(fd);

    if (!modeSupported) {
        common::Logger::warn("DisplayManager",
                             "Requested mode " + std::to_string(cfg.preferredWidth) + "x" +
                             std::to_string(cfg.preferredHeight) +
                             " is not supported by " +
                             (libdrmName.empty() ? std::string("connected display") : libdrmName) +
                             "; falling back to display preferred mode");
        return false;
    }

    const std::string path = "/tmp/os-eglfs-kms-" + std::to_string(getuid()) + ".json";
    std::ofstream out(path, std::ios::trunc);
    if (!out.is_open()) {
        common::Logger::warn("DisplayManager", "Failed to write KMS config: " + path);
        return false;
    }

    const std::string modeStr = std::to_string(cfg.preferredWidth) + "x" +
                                std::to_string(cfg.preferredHeight);
    out << "{\n"
        << "  \"device\": \"" << cfg.drmDevice << "\",\n"
        << "  \"outputs\": [\n"
        << "    { \"name\": \"" << qtName << "\", \"mode\": \"" << modeStr << "\" },\n"
        << "    { \"name\": \"" << libdrmName << "\", \"mode\": \"" << modeStr << "\" }\n"
        << "  ]\n"
        << "}\n";
    out.close();

    outConfigPath = path;
    common::Logger::info("DisplayManager",
                         "Configured EGLFS KMS mode " + modeStr + " for " +
                         qtName + " (" + libdrmName + ") via " + path);
    return true;
}

void setEnvIfUnset(const char* name, const std::string& value) {
    if (std::getenv(name) == nullptr && !value.empty()) {
        setenv(name, value.c_str(), 0);
    }
}

} // namespace

DisplayManager::DisplayManager(DisplayConfig config)
    : config_(std::move(config)) {}

DisplayManager::~DisplayManager() {
    restoreDisplayAccess();
}

DrmProbeResult DisplayManager::probeDrm() const {
    DrmProbeResult result;

    if (access(config_.drmDevice.c_str(), F_OK) != 0) {
        result.errorMessage = "DRM device not found: " + config_.drmDevice +
                              " (" + std::strerror(errno) + ")";
        return result;
    }
    result.deviceExists = true;

    if (access(config_.drmDevice.c_str(), R_OK | W_OK) != 0) {
        result.errorMessage = "Insufficient permissions for " + config_.drmDevice +
                              " (" + std::strerror(errno) + ")";
        return result;
    }
    result.deviceAccessible = true;

    int fd = open(config_.drmDevice.c_str(), O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        result.errorMessage = "Failed to open " + config_.drmDevice +
                              " (" + std::strerror(errno) + ")";
        return result;
    }

    if (drmVersionPtr ver = drmGetVersion(fd)) {
        if (ver->name) {
            result.driverName = ver->name;
        }
        drmFreeVersion(ver);
    }

    drmModeResPtr res = drmModeGetResources(fd);
    if (!res) {
        result.errorMessage = "drmModeGetResources failed on " + config_.drmDevice +
                              " (" + std::strerror(errno) + ")";
        close(fd);
        return result;
    }
    result.drmResourcesOk = true;

    for (int i = 0; i < res->count_connectors; ++i) {
        drmModeConnectorPtr conn = drmModeGetConnector(fd, res->connectors[i]);
        if (!conn) {
            continue;
        }
        if (conn->connection == DRM_MODE_CONNECTED && conn->count_modes > 0) {
            result.connectedOutput = true;
            result.connectorName = std::string(connectorTypeName(conn->connector_type)) +
                                   "-" + std::to_string(conn->connector_type_id);

            const drmModeModeInfo* chosenMode = &conn->modes[0];
            for (int m = 0; m < conn->count_modes; ++m) {
                if (conn->modes[m].type & DRM_MODE_TYPE_PREFERRED) {
                    chosenMode = &conn->modes[m];
                    break;
                }
            }
            result.width = chosenMode->hdisplay;
            result.height = chosenMode->vdisplay;
            result.refreshHz = static_cast<int>(chosenMode->vrefresh);
            drmModeFreeConnector(conn);
            break;
        }
        drmModeFreeConnector(conn);
    }

    if (!result.connectedOutput) {
        result.errorMessage = "No connected DRM output with valid modes found.";
    }

    drmModeFreeResources(res);
    close(fd);
    return result;
}

bool DisplayManager::checkTtyAccess(std::string* outError) const {
    if (access(config_.ttyDevice.c_str(), R_OK | W_OK) != 0) {
        if (outError) {
            *outError = "Cannot access TTY " + config_.ttyDevice +
                        " (" + std::strerror(errno) + ")";
        }
        return false;
    }
    return true;
}

bool DisplayManager::activateVt(int vtNumber) const {
    if (geteuid() != 0 || vtNumber <= 0) {
        return false;
    }
    int fd = open("/dev/tty0", O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        fd = open(config_.ttyDevice.c_str(), O_RDWR | O_CLOEXEC);
    }
    if (fd < 0) {
        common::Logger::warn("DisplayManager",
                             std::string("Unable to open TTY for VT activation: ") +
                             std::strerror(errno));
        return false;
    }

    if (ioctl(fd, VT_ACTIVATE, vtNumber) != 0) {
        common::Logger::warn("DisplayManager",
                             std::string("VT_ACTIVATE failed: ") + std::strerror(errno));
        close(fd);
        return false;
    }
    ioctl(fd, VT_WAITACTIVE, vtNumber);
    close(fd);

    // Clear any leftover kernel/fsck text on target VT
    int ttyFd = open(config_.ttyDevice.c_str(), O_WRONLY | O_CLOEXEC);
    if (ttyFd >= 0) {
        static const char kClearSeq[] = "\033[2J\033[H\033[?25l";
        [[maybe_unused]] ssize_t n = write(ttyFd, kClearSeq, sizeof(kClearSeq) - 1);
        close(ttyFd);
    }

    common::Logger::info("DisplayManager", "Activated VT" + std::to_string(vtNumber));
    return true;
}

bool DisplayManager::setVtGraphicsMode(bool graphics) const {
    if (geteuid() != 0) {
        return false;
    }
    int ttyFd = open(config_.ttyDevice.c_str(), O_RDWR | O_CLOEXEC);
    if (ttyFd < 0) {
        return false;
    }
    if (!graphics) {
        static const char kShowCursorSeq[] = "\033[?25h";
        [[maybe_unused]] ssize_t n = write(ttyFd, kShowCursorSeq, sizeof(kShowCursorSeq) - 1);
    }
    const int rc = ioctl(ttyFd, KDSETMODE, graphics ? KD_GRAPHICS : KD_TEXT);
    close(ttyFd);
    return rc == 0;
}

bool DisplayManager::chownWithBackup(const std::string& path, uid_t uid, gid_t gid) {
    struct stat st{};
    if (stat(path.c_str(), &st) != 0) {
        return false;
    }
    if (chown(path.c_str(), uid, gid) != 0) {
        common::Logger::warn("DisplayManager",
                             "Failed to chown " + path + ": " + std::strerror(errno));
        return false;
    }
    savedOwnership_.push_back({path, st.st_uid, st.st_gid});
    return true;
}

bool DisplayManager::grantDisplayAccess(uid_t uid, gid_t gid, std::string* outError) {
    if (geteuid() != 0) {
        if (outError) {
            *outError = "Root privileges required to transfer display device ownership.";
        }
        return false;
    }

    restoreDisplayAccess();

    if (!chownWithBackup(config_.drmDevice, uid, gid)) {
        if (outError) {
            *outError = "Failed to grant access to DRM device " + config_.drmDevice;
        }
        return false;
    }

    // Optional render node
    if (access("/dev/dri/renderD128", F_OK) == 0) {
        chownWithBackup("/dev/dri/renderD128", uid, gid);
    }

    // TTY1 access for VT ownership
    if (access(config_.ttyDevice.c_str(), F_OK) == 0) {
        chownWithBackup(config_.ttyDevice, uid, gid);
    }

    // Input devices for libinput
    if (DIR* dir = opendir("/dev/input")) {
        struct dirent* entry = nullptr;
        while ((entry = readdir(dir)) != nullptr) {
            std::string name(entry->d_name);
            if (name.rfind("event", 0) == 0 || name == "mice" || name.rfind("mouse", 0) == 0) {
                chownWithBackup("/dev/input/" + name, uid, gid);
            }
        }
        closedir(dir);
    }

    common::Logger::info("DisplayManager",
                         "Granted DRM/TTY/input device access to uid=" + std::to_string(uid));
    return true;
}

void DisplayManager::restoreDisplayAccess() {
    if (geteuid() != 0 || savedOwnership_.empty()) {
        savedOwnership_.clear();
        return;
    }
    for (auto it = savedOwnership_.rbegin(); it != savedOwnership_.rend(); ++it) {
        if (chown(it->path.c_str(), it->uid, it->gid) != 0) {
            common::Logger::warn("DisplayManager",
                                 "Failed to restore ownership on " + it->path + ": " +
                                 std::strerror(errno));
        }
    }
    savedOwnership_.clear();
    common::Logger::info("DisplayManager", "Restored display/input device ownership");
}

void DisplayManager::configureQtEnvironment() const {
    setEnvIfUnset("QT_QPA_PLATFORM", config_.qtPlatform);
    if (config_.qtPlatform == "eglfs") {
        setEnvIfUnset("QT_QPA_EGLFS_INTEGRATION", config_.eglfsIntegration);
        setEnvIfUnset("QT_QPA_EGLFS_HIDECURSOR", "0");

        if (config_.eglfsIntegration == "eglfs_kms" &&
            std::getenv("QT_QPA_EGLFS_KMS_CONFIG") == nullptr) {
            std::string kmsConfigPath;
            if (prepareKmsModeConfig(config_, kmsConfigPath)) {
                setenv("QT_QPA_EGLFS_KMS_CONFIG", kmsConfigPath.c_str(), 1);
            }
        }
    }

    const char* activeQpa = std::getenv("QT_QPA_PLATFORM");
    const char* activeInt = std::getenv("QT_QPA_EGLFS_INTEGRATION");
    const char* activeKms = std::getenv("QT_QPA_EGLFS_KMS_CONFIG");
    common::Logger::info("DisplayManager",
                         std::string("Qt QPA=") + (activeQpa ? activeQpa : "<unset>") +
                         ", EGLFS_INTEGRATION=" + (activeInt ? activeInt : "<unset>") +
                         ", KMS_CONFIG=" + (activeKms ? activeKms : "<default>"));
}

} // namespace os::display
