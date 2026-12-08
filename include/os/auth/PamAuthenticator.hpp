#pragma once

#include <memory>
#include <string>

typedef struct pam_handle pam_handle_t;

namespace os::auth {

/**
 * @brief RAII wrapper around an authenticated PAM handle for session lifecycle.
 */
class PamSessionHandle {
public:
    PamSessionHandle() = default;
    explicit PamSessionHandle(pam_handle_t* handle, int lastStatus);
    ~PamSessionHandle();

    PamSessionHandle(const PamSessionHandle&) = delete;
    PamSessionHandle& operator=(const PamSessionHandle&) = delete;
    PamSessionHandle(PamSessionHandle&& other) noexcept;
    PamSessionHandle& operator=(PamSessionHandle&& other) noexcept;

    bool openSession(std::string* outError = nullptr);
    void closeSession();

    bool isValid() const { return handle_ != nullptr; }
    bool isSessionOpen() const { return sessionOpen_; }

private:
    pam_handle_t* handle_ = nullptr;
    int lastStatus_ = 0;
    bool sessionOpen_ = false;
};

struct AuthResult {
    bool authenticated = false;
    std::string errorMessage;
    std::unique_ptr<PamSessionHandle> pamSession;
};

/**
 * @brief Authenticates Linux user accounts via PAM without storing plaintext passwords.
 */
class PamAuthenticator {
public:
    explicit PamAuthenticator(std::string serviceName = "os-login");

    /**
     * @brief Authenticates username + password against the configured PAM service.
     *
     * The password string is never logged or persisted.
     */
    AuthResult authenticate(const std::string& username, const std::string& password) const;

    /**
     * @brief Verifies PAM account validity (e.g. pam_nologin, account expiration) for biometric unlock.
     */
    bool verifyAccount(const std::string& username, std::string* outError = nullptr) const;

private:
    std::string serviceName_;
};

} // namespace os::auth
