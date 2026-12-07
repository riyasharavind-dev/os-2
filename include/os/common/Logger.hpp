#pragma once

#include <string>

namespace os::common {

enum class LogLevel {
    Debug,
    Info,
    Warn,
    Error
};

/**
 * @brief Minimal structured logger writing to stderr (captured by systemd journal).
 *
 * Never pass plaintext credentials or secrets to Logger.
 */
class Logger {
public:
    static void setMinLevel(LogLevel level);
    static void log(LogLevel level, const std::string& component, const std::string& message);

    static void debug(const std::string& component, const std::string& message);
    static void info(const std::string& component, const std::string& message);
    static void warn(const std::string& component, const std::string& message);
    static void error(const std::string& component, const std::string& message);
};

} // namespace os::common
