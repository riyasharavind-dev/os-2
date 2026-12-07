#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"

#include <algorithm>
#include <cctype>
#include <fstream>

namespace os::common {

namespace {

std::string trim(const std::string& s) {
    auto start = std::find_if_not(s.begin(), s.end(), [](unsigned char c) { return std::isspace(c); });
    auto end = std::find_if_not(s.rbegin(), s.rend(), [](unsigned char c) { return std::isspace(c); }).base();
    if (start >= end) {
        return {};
    }
    return std::string(start, end);
}

} // namespace

bool Config::loadFromFile(const std::string& filePath) {
    std::ifstream file(filePath);
    if (!file.is_open()) {
        Logger::warn("Config", "Unable to open config file: " + filePath);
        return false;
    }

    entries_.clear();
    std::string line;
    while (std::getline(file, line)) {
        std::string trimmed = trim(line);
        if (trimmed.empty() || trimmed[0] == '#') {
            continue;
        }
        auto sep = trimmed.find('=');
        if (sep == std::string::npos) {
            continue;
        }
        std::string key = trim(trimmed.substr(0, sep));
        std::string value = trim(trimmed.substr(sep + 1));
        if (!key.empty()) {
            entries_[key] = value;
        }
    }

    Logger::info("Config", "Loaded configuration from " + filePath);
    return true;
}

std::string Config::getString(const std::string& key, const std::string& defaultValue) const {
    auto it = entries_.find(key);
    return it != entries_.end() ? it->second : defaultValue;
}

int Config::getInt(const std::string& key, int defaultValue) const {
    auto it = entries_.find(key);
    if (it == entries_.end()) {
        return defaultValue;
    }
    try {
        return std::stoi(it->second);
    } catch (...) {
        return defaultValue;
    }
}

bool Config::getBool(const std::string& key, bool defaultValue) const {
    auto it = entries_.find(key);
    if (it == entries_.end()) {
        return defaultValue;
    }
    std::string val = it->second;
    std::transform(val.begin(), val.end(), val.begin(), [](unsigned char c) { return std::tolower(c); });
    if (val == "1" || val == "true" || val == "yes" || val == "on") {
        return true;
    }
    if (val == "0" || val == "false" || val == "no" || val == "off") {
        return false;
    }
    return defaultValue;
}

bool Config::hasKey(const std::string& key) const {
    return entries_.find(key) != entries_.end();
}

} // namespace os::common
