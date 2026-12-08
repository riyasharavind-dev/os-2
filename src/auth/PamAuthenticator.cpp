#include "os/auth/PamAuthenticator.hpp"
#include "os/common/Logger.hpp"

#include <cstdlib>
#include <cstring>
#include <security/pam_appl.h>
#include <utility>

namespace os::auth {

namespace {

struct ConversationData {
    const std::string* username = nullptr;
    const std::string* password = nullptr;
};

int pamConversation(int numMsg,
                    const struct pam_message** msg,
                    struct pam_response** resp,
                    void* appdataPtr) {
    if (numMsg <= 0 || !msg || !resp || !appdataPtr) {
        return PAM_CONV_ERR;
    }

    auto* data = static_cast<ConversationData*>(appdataPtr);
    auto* responses = static_cast<struct pam_response*>(
        std::calloc(static_cast<size_t>(numMsg), sizeof(struct pam_response)));
    if (!responses) {
        return PAM_BUF_ERR;
    }

    for (int i = 0; i < numMsg; ++i) {
        switch (msg[i]->msg_style) {
        case PAM_PROMPT_ECHO_OFF:
            responses[i].resp = data->password ? strdup(data->password->c_str()) : strdup("");
            responses[i].resp_retcode = 0;
            break;
        case PAM_PROMPT_ECHO_ON:
            responses[i].resp = data->username ? strdup(data->username->c_str()) : strdup("");
            responses[i].resp_retcode = 0;
            break;
        case PAM_ERROR_MSG:
        case PAM_TEXT_INFO:
            responses[i].resp = nullptr;
            responses[i].resp_retcode = 0;
            break;
        default:
            for (int j = 0; j < i; ++j) {
                if (responses[j].resp) {
                    explicit_bzero(responses[j].resp, std::strlen(responses[j].resp));
                    std::free(responses[j].resp);
                }
            }
            std::free(responses);
            return PAM_CONV_ERR;
        }
    }

    *resp = responses;
    return PAM_SUCCESS;
}

} // namespace

PamSessionHandle::PamSessionHandle(pam_handle_t* handle, int lastStatus)
    : handle_(handle), lastStatus_(lastStatus) {}

PamSessionHandle::~PamSessionHandle() {
    closeSession();
    if (handle_) {
        pam_end(handle_, lastStatus_);
        handle_ = nullptr;
    }
}

PamSessionHandle::PamSessionHandle(PamSessionHandle&& other) noexcept
    : handle_(other.handle_),
      lastStatus_(other.lastStatus_),
      sessionOpen_(other.sessionOpen_) {
    other.handle_ = nullptr;
    other.sessionOpen_ = false;
}

PamSessionHandle& PamSessionHandle::operator=(PamSessionHandle&& other) noexcept {
    if (this != &other) {
        closeSession();
        if (handle_) {
            pam_end(handle_, lastStatus_);
        }
        handle_ = other.handle_;
        lastStatus_ = other.lastStatus_;
        sessionOpen_ = other.sessionOpen_;
        other.handle_ = nullptr;
        other.sessionOpen_ = false;
    }
    return *this;
}

bool PamSessionHandle::openSession(std::string* outError) {
    if (!handle_) {
        if (outError) *outError = "Invalid PAM handle.";
        return false;
    }
    if (sessionOpen_) {
        return true;
    }

    int rc = pam_setcred(handle_, PAM_ESTABLISH_CRED);
    if (rc != PAM_SUCCESS) {
        lastStatus_ = rc;
        if (outError) *outError = std::string("pam_setcred failed: ") + pam_strerror(handle_, rc);
        return false;
    }

    rc = pam_open_session(handle_, 0);
    if (rc != PAM_SUCCESS) {
        lastStatus_ = rc;
        pam_setcred(handle_, PAM_DELETE_CRED);
        if (outError) *outError = std::string("pam_open_session failed: ") + pam_strerror(handle_, rc);
        return false;
    }

    lastStatus_ = PAM_SUCCESS;
    sessionOpen_ = true;
    return true;
}

void PamSessionHandle::closeSession() {
    if (handle_ && sessionOpen_) {
        int rc = pam_close_session(handle_, 0);
        pam_setcred(handle_, PAM_DELETE_CRED);
        lastStatus_ = rc;
        sessionOpen_ = false;
    }
}

PamAuthenticator::PamAuthenticator(std::string serviceName)
    : serviceName_(std::move(serviceName)) {}

AuthResult PamAuthenticator::authenticate(const std::string& username,
                                          const std::string& password) const {
    AuthResult result;

    if (username.empty()) {
        result.errorMessage = "Username is required.";
        return result;
    }

    ConversationData convData{&username, &password};
    struct pam_conv conv{pamConversation, &convData};

    pam_handle_t* pamh = nullptr;
    int rc = pam_start(serviceName_.c_str(), username.c_str(), &conv, &pamh);
    if (rc != PAM_SUCCESS) {
        result.errorMessage = "Authentication service initialization failed.";
        common::Logger::error("PamAuthenticator",
                              std::string("pam_start failed: ") +
                              (pamh ? pam_strerror(pamh, rc) : std::to_string(rc)));
        if (pamh) {
            pam_end(pamh, rc);
        }
        return result;
    }

    rc = pam_authenticate(pamh, PAM_DISALLOW_NULL_AUTHTOK);
    if (rc != PAM_SUCCESS) {
        common::Logger::warn("PamAuthenticator",
                             "Authentication failed for user '" + username + "': " +
                             pam_strerror(pamh, rc));
        result.errorMessage = "Incorrect username or password.";
        pam_end(pamh, rc);
        return result;
    }

    rc = pam_acct_mgmt(pamh, 0);
    if (rc != PAM_SUCCESS) {
        common::Logger::warn("PamAuthenticator",
                             "Account check failed for user '" + username + "': " +
                             pam_strerror(pamh, rc));
        result.errorMessage = std::string("Account unavailable: ") + pam_strerror(pamh, rc);
        pam_end(pamh, rc);
        return result;
    }

    common::Logger::info("PamAuthenticator", "Authenticated user '" + username + "'");
    result.authenticated = true;
    result.pamSession = std::make_unique<PamSessionHandle>(pamh, PAM_SUCCESS);
    return result;
}

bool PamAuthenticator::verifyAccount(const std::string& username, std::string* outError) const {
    if (username.empty()) {
        if (outError) *outError = "Username is required.";
        return false;
    }

    ConversationData convData{&username, nullptr};
    struct pam_conv conv{pamConversation, &convData};

    pam_handle_t* pamh = nullptr;
    int rc = pam_start(serviceName_.c_str(), username.c_str(), &conv, &pamh);
    if (rc != PAM_SUCCESS) {
        if (outError) {
            *outError = "Authentication service initialization failed.";
        }
        if (pamh) {
            pam_end(pamh, rc);
        }
        return false;
    }

    rc = pam_acct_mgmt(pamh, 0);
    if (rc != PAM_SUCCESS) {
        if (outError) {
            *outError = std::string("Account unavailable: ") + pam_strerror(pamh, rc);
        }
        pam_end(pamh, rc);
        return false;
    }

    pam_end(pamh, PAM_SUCCESS);
    return true;
}

} // namespace os::auth
