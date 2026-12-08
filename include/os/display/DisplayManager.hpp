#pragma once

#include <string>
#include <sys/types.h>
#include <vector>

namespace os::display {

struct DisplayConfig {
    std::string qtPlatform = "eglfs";
    std::string eglfsIntegration = "eglfs_kms";
    std::string drmDevice = "/dev/dri/card0";
    std::string ttyDevice = "/dev/tty1";
    int preferredWidth = 1366;
    int preferredHeight = 768;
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

struct SavedDeviceOwnership {
    std::string path;
    uid_t uid = 0;
    gid_t gid = 0;
};

/**
 * @brief Handles DRM/KMS inspection, VT/device ownership, and Qt QPA setup.
 *
 * Must be invoked before constructing QGuiApplication so Qt loads the intended
 * platform plugin (e.g., eglfs with eglfs_kms).
 */
class DisplayManager {
public:
    explicit DisplayManager(DisplayConfig config = {});
    ~DisplayManager();

    /**
     * @brief Probes the configured DRM/KMS device using libdrm.
     */
    DrmProbeResult probeDrm() const;

    /**
     * @brief Checks whether the configured TTY device is readable/writable.
     */
    bool checkTtyAccess(std::string* outError = nullptr) const;

    /**
     * @brief Activates the target virtual terminal (e.g. VT1) so DRM Master is granted.
     */
    bool activateVt(int vtNumber = 1) const;

    /**
     * @brief Switches the configured TTY between KD_GRAPHICS and KD_TEXT to suppress fbcon flashes.
     */
    bool setVtGraphicsMode(bool graphics) const;

    /**
     * @brief Grants an authenticated non-root user ownership of DRM, TTY, and input devices.
     */
    bool grantDisplayAccess(uid_t uid, gid_t gid, std::string* outError = nullptr);

    /**
     * @brief Restores original ownership of devices modified by grantDisplayAccess().
     */
    void restoreDisplayAccess();

    /**
     * @brief Configures Qt QPA environment variables if not already set.
     */
    void configureQtEnvironment() const;

    const DisplayConfig& config() const { return config_; }

private:
    bool chownWithBackup(const std::string& path, uid_t uid, gid_t gid);

    DisplayConfig config_;
    std::vector<SavedDeviceOwnership> savedOwnership_;
};

} // namespace os::display
