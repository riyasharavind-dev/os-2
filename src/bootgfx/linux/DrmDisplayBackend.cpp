#include "os/bootgfx/DrmDisplayBackend.hpp"
#include "os/common/Logger.hpp"

#include <algorithm>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#include <xf86drm.h>

namespace os::bootgfx {

DrmDisplayBackend::DrmDisplayBackend(std::string drmDevice)
    : drmDevice_(std::move(drmDevice)) {}

DrmDisplayBackend::~DrmDisplayBackend() {
    shutdown();
}

bool DrmDisplayBackend::initialize(uint32_t preferredWidth, uint32_t preferredHeight) {
    shutdown();

    fd_ = open(drmDevice_.c_str(), O_RDWR | O_CLOEXEC);
    if (fd_ < 0) {
        common::Logger::error("DrmDisplayBackend",
                              "Failed to open " + drmDevice_ + ": " + std::strerror(errno));
        return false;
    }

    if (drmSetMaster(fd_) != 0) {
        common::Logger::warn("DrmDisplayBackend",
                             std::string("drmSetMaster warning: ") + std::strerror(errno));
    }

    drmModeResPtr res = drmModeGetResources(fd_);
    if (!res) {
        common::Logger::error("DrmDisplayBackend", "drmModeGetResources failed");
        shutdown();
        return false;
    }

    drmModeConnectorPtr chosenConn = nullptr;
    for (int i = 0; i < res->count_connectors; ++i) {
        drmModeConnectorPtr conn = drmModeGetConnector(fd_, res->connectors[i]);
        if (!conn) {
            continue;
        }
        if (conn->connection == DRM_MODE_CONNECTED && conn->count_modes > 0) {
            chosenConn = conn;
            break;
        }
        drmModeFreeConnector(conn);
    }

    if (!chosenConn) {
        common::Logger::error("DrmDisplayBackend", "No connected DRM output found");
        drmModeFreeResources(res);
        shutdown();
        return false;
    }

    connectorId_ = chosenConn->connector_id;

    // Select requested resolution if supported; otherwise fall back to preferred mode
    const drmModeModeInfo* chosenMode = nullptr;
    if (preferredWidth > 0 && preferredHeight > 0) {
        for (int m = 0; m < chosenConn->count_modes; ++m) {
            if (chosenConn->modes[m].hdisplay == preferredWidth &&
                chosenConn->modes[m].vdisplay == preferredHeight) {
                chosenMode = &chosenConn->modes[m];
                break;
            }
        }
    }
    if (!chosenMode) {
        for (int m = 0; m < chosenConn->count_modes; ++m) {
            if (chosenConn->modes[m].type & DRM_MODE_TYPE_PREFERRED) {
                chosenMode = &chosenConn->modes[m];
                break;
            }
        }
    }
    if (!chosenMode) {
        chosenMode = &chosenConn->modes[0];
    }

    mode_ = *chosenMode;
    width_ = mode_.hdisplay;
    height_ = mode_.vdisplay;

    // Find a compatible CRTC
    crtcId_ = 0;
    if (chosenConn->encoder_id != 0) {
        if (drmModeEncoderPtr enc = drmModeGetEncoder(fd_, chosenConn->encoder_id)) {
            crtcId_ = enc->crtc_id;
            drmModeFreeEncoder(enc);
        }
    }
    if (crtcId_ == 0) {
        for (int e = 0; e < chosenConn->count_encoders && crtcId_ == 0; ++e) {
            drmModeEncoderPtr enc = drmModeGetEncoder(fd_, chosenConn->encoders[e]);
            if (!enc) {
                continue;
            }
            for (int c = 0; c < res->count_crtcs; ++c) {
                if (enc->possible_crtcs & (1u << c)) {
                    crtcId_ = res->crtcs[c];
                    break;
                }
            }
            drmModeFreeEncoder(enc);
        }
    }

    drmModeFreeConnector(chosenConn);
    drmModeFreeResources(res);

    if (crtcId_ == 0) {
        common::Logger::error("DrmDisplayBackend", "No usable CRTC found for connected output");
        shutdown();
        return false;
    }

    if (!createDumbBuffer(buffers_[0]) || !createDumbBuffer(buffers_[1])) {
        shutdown();
        return false;
    }

    frontIndex_ = 0;
    if (drmModeSetCrtc(fd_, crtcId_, buffers_[frontIndex_].fbId, 0, 0,
                       &connectorId_, 1, &mode_) != 0) {
        common::Logger::error("DrmDisplayBackend",
                              std::string("drmModeSetCrtc failed: ") + std::strerror(errno));
        shutdown();
        return false;
    }
    drmModeDirtyFB(fd_, buffers_[frontIndex_].fbId, nullptr, 0);

    initialized_ = true;
    common::Logger::info("DrmDisplayBackend",
                         "Initialized DRM/KMS " + std::to_string(width_) + "x" +
                         std::to_string(height_) + " on connector " +
                         std::to_string(connectorId_));
    return true;
}

bool DrmDisplayBackend::createDumbBuffer(DumbBuffer& buf) {
    struct drm_mode_create_dumb creq{};
    creq.width = width_;
    creq.height = height_;
    creq.bpp = 32;

    if (drmIoctl(fd_, DRM_IOCTL_MODE_CREATE_DUMB, &creq) < 0) {
        common::Logger::error("DrmDisplayBackend",
                              std::string("DRM_IOCTL_MODE_CREATE_DUMB failed: ") +
                              std::strerror(errno));
        return false;
    }

    buf.handle = creq.handle;
    buf.pitch = creq.pitch;
    buf.size = creq.size;

    if (drmModeAddFB(fd_, width_, height_, 24, 32, buf.pitch, buf.handle, &buf.fbId) != 0) {
        common::Logger::error("DrmDisplayBackend",
                              std::string("drmModeAddFB failed: ") + std::strerror(errno));
        return false;
    }

    struct drm_mode_map_dumb mreq{};
    mreq.handle = buf.handle;
    if (drmIoctl(fd_, DRM_IOCTL_MODE_MAP_DUMB, &mreq) < 0) {
        common::Logger::error("DrmDisplayBackend",
                              std::string("DRM_IOCTL_MODE_MAP_DUMB failed: ") +
                              std::strerror(errno));
        return false;
    }

    void* mapped = mmap(nullptr, buf.size, PROT_READ | PROT_WRITE, MAP_SHARED, fd_, mreq.offset);
    if (mapped == MAP_FAILED) {
        common::Logger::error("DrmDisplayBackend",
                              std::string("mmap dumb buffer failed: ") + std::strerror(errno));
        return false;
    }

    buf.map = static_cast<uint32_t*>(mapped);
    // Clear to pure black (#000000) immediately
    std::fill_n(buf.map, buf.size / sizeof(uint32_t), 0xFF000000u);
    return true;
}

void DrmDisplayBackend::destroyDumbBuffer(DumbBuffer& buf) {
    if (buf.map && buf.map != MAP_FAILED) {
        munmap(buf.map, buf.size);
        buf.map = nullptr;
    }
    if (fd_ >= 0 && buf.fbId != 0) {
        drmModeRmFB(fd_, buf.fbId);
        buf.fbId = 0;
    }
    if (fd_ >= 0 && buf.handle != 0) {
        struct drm_mode_destroy_dumb dreq{};
        dreq.handle = buf.handle;
        drmIoctl(fd_, DRM_IOCTL_MODE_DESTROY_DUMB, &dreq);
        buf.handle = 0;
    }
    buf.pitch = 0;
    buf.size = 0;
}

bool DrmDisplayBackend::acquireBackBuffer(PixelBufferView& outView) {
    if (!initialized_) {
        return false;
    }
    const int backIndex = 1 - frontIndex_;
    DumbBuffer& back = buffers_[backIndex];
    if (!back.map) {
        return false;
    }
    outView.pixels = back.map;
    outView.width = width_;
    outView.height = height_;
    outView.stridePixels = back.pitch / sizeof(uint32_t);
    return true;
}

bool DrmDisplayBackend::present() {
    if (!initialized_) {
        return false;
    }
    const int nextFront = 1 - frontIndex_;
    if (drmModeSetCrtc(fd_, crtcId_, buffers_[nextFront].fbId, 0, 0,
                       &connectorId_, 1, &mode_) != 0) {
        return false;
    }
    // Required by vmwgfx to flush dumb-buffer updates to host display
    drmModeDirtyFB(fd_, buffers_[nextFront].fbId, nullptr, 0);
    frontIndex_ = nextFront;
    return true;
}

void DrmDisplayBackend::shutdown() {
    destroyDumbBuffer(buffers_[0]);
    destroyDumbBuffer(buffers_[1]);
    if (fd_ >= 0) {
        drmDropMaster(fd_);
        close(fd_);
        fd_ = -1;
    }
    connectorId_ = 0;
    crtcId_ = 0;
    width_ = 0;
    height_ = 0;
    initialized_ = false;
}

} // namespace os::bootgfx
