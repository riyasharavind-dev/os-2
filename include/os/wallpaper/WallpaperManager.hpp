#pragma once

#include <string>

namespace os::wallpaper {

struct WallpaperSettings {
    std::string filePath;
    std::string fillMode = "fill";
    std::string backgroundColor = "#0b0f17";
};

/**
 * @brief Loads and resolves configurable wallpaper settings for the desktop.
 */
class WallpaperManager {
public:
    explicit WallpaperManager(WallpaperSettings settings = {});

    bool loadFromConfigFile(const std::string& configPath);
    bool setWallpaperPath(const std::string& filePath);

    /**
     * @brief Returns a file:// URL for QML Image if the wallpaper exists on disk.
     */
    std::string wallpaperUrl() const;
    bool hasValidWallpaper() const;

    const WallpaperSettings& settings() const { return settings_; }

private:
    WallpaperSettings settings_;
};

} // namespace os::wallpaper
