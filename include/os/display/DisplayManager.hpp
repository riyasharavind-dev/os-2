#pragma once

#include <string>

namespace os::display {

struct DisplayConfig {
    std::string qtPlatform = "eglfs";
    std::string eglfsIntegration = "eglfs_kms";
    std::string drmDevice = "/dev/dri/card0";
    std::string ttyDevice = "/dev/tty1";
};

struct DrmProbeResult {
    bool deviceExists = false;
    bool deviceAccessible = false;
    bool drmResourcesOk = false;
    bool connectedOutput = false;
    std::string driverName;
    std::string connectorName;
    int width = 0;
    int height = 0;
    int refreshHz = 0;
    std::string errorMessage;
};

/**
 * @brief Handles DRM/KMS inspection, VT checks, and Qt QPA environment setup.
 *
 * Must be invoked before constructing QGuiApplication so Qt loads the intended
 * platform plugin (e.g., eglfs with eglfs_kms).
 */
class DisplayManager {
public:
    explicit DisplayManager(DisplayConfig config = {});

    /**
     * @brief Probes the configured DRM/KMS device using libdrm.
     */
    DrmProbeResult probeDrm() const;

    /**
     * @brief Checks whether the configured TTY device is readable/writable.
     */
    bool checkTtyAccess(std::string* outError = nullptr) const;

    /**
     * @brief Configures Qt QPA environment variables if not already set.
     */
    void configureQtEnvironment() const;

    const DisplayConfig& config() const { return config_; }

private:
    DisplayConfig config_;
};

} // namespace os::display
