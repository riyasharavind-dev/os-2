#pragma once

#include "os/auth/PamAuthenticator.hpp"

#include <memory>
#include <optional>
#include <string>
#include <sys/types.h>

namespace os::session {

struct UserSessionInfo {
    std::string username;
    uid_t uid = 0;
    gid_t gid = 0;
    std::string homeDir;
    std::string shell;
    std::string runtimeDir;
};

/**
 * @brief Coordinates PAM authentication, Linux user lookup, and session lifecycle.
 */
class SessionManager {
public:
    explicit SessionManager(std::string pamService = "os-login");
    ~SessionManager();

    /**
     * @brief Authenticates and opens a Linux user session.
     * @return true if authentication and session setup succeeded.
     */
    bool beginSession(const std::string& username,
                      const std::string& password,
                      std::string* outError = nullptr);

    /**
     * @brief Closes the active user session and releases PAM resources.
     */
    void endSession();

    bool isActive() const { return activeInfo_.has_value(); }
    const std::optional<UserSessionInfo>& activeUser() const { return activeInfo_; }

    /**
     * @brief Drops root privileges in a forked child process and sets user environment.
     */
    static bool applyChildProcessCredentials(const UserSessionInfo& info,
                                             std::string* outError = nullptr);

private:
    std::string pamService_;
    std::optional<UserSessionInfo> activeInfo_;
    std::unique_ptr<auth::PamSessionHandle> pamSession_;
};

} // namespace os::session
