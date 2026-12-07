#pragma once

#include <cstdint>
#include <cstring>
#include <string>
#include <sys/socket.h>
#include <unistd.h>

namespace os::shell::ipc {

inline bool writeAll(int fd, const void* buf, size_t len) {
    const auto* ptr = static_cast<const uint8_t*>(buf);
    size_t sent = 0;
    while (sent < len) {
        ssize_t n = write(fd, ptr + sent, len - sent);
        if (n <= 0) {
            return false;
        }
        sent += static_cast<size_t>(n);
    }
    return true;
}

inline bool readAll(int fd, void* buf, size_t len) {
    auto* ptr = static_cast<uint8_t*>(buf);
    size_t recvd = 0;
    while (recvd < len) {
        ssize_t n = read(fd, ptr + recvd, len - recvd);
        if (n <= 0) {
            return false;
        }
        recvd += static_cast<size_t>(n);
    }
    return true;
}

inline bool sendString(int fd, const std::string& value) {
    if (value.size() > 4096) {
        return false;
    }
    uint32_t len = static_cast<uint32_t>(value.size());
    if (!writeAll(fd, &len, sizeof(len))) {
        return false;
    }
    return len == 0 || writeAll(fd, value.data(), len);
}

inline bool recvString(int fd, std::string& out) {
    uint32_t len = 0;
    if (!readAll(fd, &len, sizeof(len)) || len > 4096) {
        return false;
    }
    out.assign(len, '\0');
    if (len == 0) {
        return true;
    }
    return readAll(fd, out.data(), len);
}

inline void wipeString(std::string& s) {
    if (!s.empty()) {
        explicit_bzero(s.data(), s.size());
        s.clear();
    }
}

} // namespace os::shell::ipc
