#include "os/session/SessionManager.hpp"
#include "os/common/Logger.hpp"

#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <grp.h>
#include <pwd.h>
#include <sys/stat.h>
#include <unistd.h>
#include <vector>

namespace os::session {

namespace {

bool lookupUser(const std::string& username, UserSessionInfo& info, std::string* outError) {
    long bufSize = sysconf(_SC_GETPW_R_SIZE_MAX);
    if (bufSize <= 0) {
        bufSize = 16384;
    }

    std::vector<char> buffer(static_cast<size_t>(bufSize));
    struct passwd pwd{};
    struct passwd* result = nullptr;

    int rc = getpwnam_r(username.c_str(), &pwd, buffer.data(), buffer.size(), &result);
    if (rc != 0 || !result) {
        if (outError) {
            *outError = "User account lookup failed for '" + username + "'.";
        }
        return false;
    }

    info.username = result->pw_name ? result->pw_name : username;
    info.uid = result->pw_uid;
    info.gid = result->pw_gid;
    info.homeDir = result->pw_dir ? result->pw_dir : "/";
    info.shell = result->pw_shell ? result->pw_shell : "/bin/sh";
    info.runtimeDir = "/run/user/" + std::to_string(info.uid);
    return true;
}

void ensureRuntimeDir(const UserSessionInfo& info) {
    if (geteuid() != 0) {
        return;
    }
    if (mkdir("/run/user", 0755) != 0 && errno != EEXIST) {
        common::Logger::warn("SessionManager",
                             std::string("Could not create /run/user: ") + std::strerror(errno));
        return;
    }
    if (mkdir(info.runtimeDir.c_str(), 0700) != 0 && errno != EEXIST) {
        common::Logger::warn("SessionManager",
                             "Could not create " + info.runtimeDir + ": " + std::strerror(errno));
        return;
    }
    if (chown(info.runtimeDir.c_str(), info.uid, info.gid) != 0) {
        common::Logger::warn("SessionManager",
                             "Could not chown " + info.runtimeDir + ": " + std::strerror(errno));
    }
}

} // namespace

SessionManager::SessionManager(std::string pamService)
    : pamService_(std::move(pamService)) {}

SessionManager::~SessionManager() {
    endSession();
}

bool SessionManager::beginSession(const std::string& username,
                                  const std::string& password,
                                  std::string* outError) {
    if (isActive()) {
        endSession();
    }

    auth::PamAuthenticator authenticator(pamService_);
    auth::AuthResult authResult = authenticator.authenticate(username, password);
    if (!authResult.authenticated || !authResult.pamSession) {
        if (outError) {
            *outError = authResult.errorMessage;
        }
        return false;
    }

    UserSessionInfo info;
    if (!lookupUser(username, info, outError)) {
        return false;
    }

    std::string pamError;
    if (!authResult.pamSession->openSession(&pamError)) {
        common::Logger::error("SessionManager", pamError);
        if (outError) {
            *outError = "Failed to open user session.";
        }
        return false;
    }

    ensureRuntimeDir(info);

    pamSession_ = std::move(authResult.pamSession);
    activeInfo_ = info;

    common::Logger::info("SessionManager",
                         "Opened session for user '" + info.username +
                         "' (uid=" + std::to_string(info.uid) + ")");
    return true;
}

void SessionManager::endSession() {
    if (activeInfo_) {
        common::Logger::info("SessionManager",
                             "Closing session for user '" + activeInfo_->username + "'");
    }
    if (pamSession_) {
        pamSession_->closeSession();
        pamSession_.reset();
    }
    activeInfo_.reset();
}

bool SessionManager::applyChildProcessCredentials(const UserSessionInfo& info,
                                                  std::string* outError) {
    if (initgroups(info.username.c_str(), info.gid) != 0) {
        if (outError) *outError = std::string("initgroups failed: ") + std::strerror(errno);
        return false;
    }
    if (setgid(info.gid) != 0) {
        if (outError) *outError = std::string("setgid failed: ") + std::strerror(errno);
        return false;
    }
    if (setuid(info.uid) != 0) {
        if (outError) *outError = std::string("setuid failed: ") + std::strerror(errno);
        return false;
    }
    if (geteuid() != info.uid || getuid() != info.uid) {
        if (outError) *outError = "Privilege drop verification failed.";
        return false;
    }

    setenv("HOME", info.homeDir.c_str(), 1);
    setenv("USER", info.username.c_str(), 1);
    setenv("LOGNAME", info.username.c_str(), 1);
    setenv("SHELL", info.shell.c_str(), 1);
    setenv("XDG_RUNTIME_DIR", info.runtimeDir.c_str(), 1);
    const std::string dbusAddr = "unix:path=" + info.runtimeDir + "/bus";
    setenv("DBUS_SESSION_BUS_ADDRESS", dbusAddr.c_str(), 0);
    const std::string pulseDir = info.runtimeDir + "/pulse";
    setenv("PULSE_RUNTIME_PATH", pulseDir.c_str(), 0);

    if (chdir(info.homeDir.c_str()) != 0) {
        chdir("/");
    }
    return true;
}

} // namespace os::session
