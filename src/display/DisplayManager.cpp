#include "os/display/DisplayManager.hpp"
#include "os/common/Logger.hpp"

#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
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

void setEnvIfUnset(const char* name, const std::string& value) {
    if (std::getenv(name) == nullptr && !value.empty()) {
        setenv(name, value.c_str(), 0);
    }
}

} // namespace

DisplayManager::DisplayManager(DisplayConfig config)
    : config_(std::move(config)) {}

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

void DisplayManager::configureQtEnvironment() const {
    setEnvIfUnset("QT_QPA_PLATFORM", config_.qtPlatform);
    if (config_.qtPlatform == "eglfs") {
        setEnvIfUnset("QT_QPA_EGLFS_INTEGRATION", config_.eglfsIntegration);
        setEnvIfUnset("QT_QPA_EGLFS_HIDECURSOR", "0");
    }

    const char* activeQpa = std::getenv("QT_QPA_PLATFORM");
    const char* activeInt = std::getenv("QT_QPA_EGLFS_INTEGRATION");
    common::Logger::info("DisplayManager",
                         std::string("Qt QPA=") + (activeQpa ? activeQpa : "<unset>") +
                         ", EGLFS_INTEGRATION=" + (activeInt ? activeInt : "<unset>"));
}

} // namespace os::display
