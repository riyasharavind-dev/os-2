#include "os/wallpaper/WallpaperManager.hpp"
#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"

#include <unistd.h>

namespace os::wallpaper {

WallpaperManager::WallpaperManager(WallpaperSettings settings)
    : settings_(std::move(settings)) {}

bool WallpaperManager::loadFromConfigFile(const std::string& configPath) {
    common::Config cfg;
    if (!cfg.loadFromFile(configPath)) {
        return false;
    }

    settings_.filePath = cfg.getString("wallpaper_path", settings_.filePath);
    settings_.fillMode = cfg.getString("wallpaper_mode", settings_.fillMode);
    settings_.backgroundColor = cfg.getString("background_color", settings_.backgroundColor);

    common::Logger::info("WallpaperManager",
                         "Wallpaper path='" + settings_.filePath +
                         "', mode='" + settings_.fillMode + "'");
    return true;
}

bool WallpaperManager::setWallpaperPath(const std::string& filePath) {
    if (filePath.empty() || access(filePath.c_str(), R_OK) != 0) {
        return false;
    }
    settings_.filePath = filePath;
    return true;
}

bool WallpaperManager::hasValidWallpaper() const {
    return !settings_.filePath.empty() && access(settings_.filePath.c_str(), R_OK) == 0;
}

std::string WallpaperManager::wallpaperUrl() const {
    if (!hasValidWallpaper()) {
        return {};
    }
    if (settings_.filePath.rfind("file://", 0) == 0 ||
        settings_.filePath.rfind("qrc:/", 0) == 0) {
        return settings_.filePath;
    }
    return "file://" + settings_.filePath;
}

} // namespace os::wallpaper
