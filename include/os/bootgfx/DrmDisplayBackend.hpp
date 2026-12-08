#pragma once

#include "os/bootgfx/BootGraphicsTypes.hpp"

#include <cstdint>
#include <string>
#include <xf86drmMode.h>

namespace os::bootgfx {

struct DumbBuffer {
    uint32_t fbId = 0;
    uint32_t handle = 0;
    uint32_t pitch = 0;
    uint64_t size = 0;
    uint32_t* map = nullptr;
};

/**
 * @brief Linux DRM/KMS dumb-buffer implementation of IDisplayBackend.
 *
 * Works with vmwgfx and standard KMS drivers without X11, Wayland, Mesa, or Qt.
 */
class DrmDisplayBackend final : public IDisplayBackend {
public:
    explicit DrmDisplayBackend(std::string drmDevice = "/dev/dri/card0");
    ~DrmDisplayBackend() override;

    DrmDisplayBackend(const DrmDisplayBackend&) = delete;
    DrmDisplayBackend& operator=(const DrmDisplayBackend&) = delete;

    bool initialize(uint32_t preferredWidth, uint32_t preferredHeight) override;
    uint32_t width() const override { return width_; }
    uint32_t height() const override { return height_; }

    bool acquireBackBuffer(PixelBufferView& outView) override;
    bool present() override;
    void shutdown() override;

private:
    bool createDumbBuffer(DumbBuffer& buf);
    void destroyDumbBuffer(DumbBuffer& buf);

    std::string drmDevice_;
    int fd_ = -1;
    uint32_t connectorId_ = 0;
    uint32_t crtcId_ = 0;
    drmModeModeInfo mode_{};
    uint32_t width_ = 0;
    uint32_t height_ = 0;

    DumbBuffer buffers_[2]{};
    int frontIndex_ = 0;
    bool initialized_ = false;
};

} // namespace os::bootgfx
