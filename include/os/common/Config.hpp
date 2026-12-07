#pragma once

#include <string>
#include <unordered_map>

namespace os::common {

/**
 * @brief Lightweight key=value configuration file parser.
 *
 * Supports `#` comments, whitespace trimming, and typed accessors with defaults.
 */
class Config {
public:
    Config() = default;

    /**
     * @brief Loads configuration entries from a file on disk.
     * @param filePath Path to the configuration file.
     * @return true if the file was opened and parsed; false otherwise.
     */
    bool loadFromFile(const std::string& filePath);

    std::string getString(const std::string& key, const std::string& defaultValue = "") const;
    int getInt(const std::string& key, int defaultValue = 0) const;
    bool getBool(const std::string& key, bool defaultValue = false) const;

    bool hasKey(const std::string& key) const;

private:
    std::unordered_map<std::string, std::string> entries_;
};

} // namespace os::common
