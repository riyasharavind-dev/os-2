#pragma once

#include <cstdint>

namespace os::bootgfx {

/**
 * @brief OS-independent 32-bit XRGB8888 pixel buffer view.
 */
struct PixelBufferView {
    uint32_t* pixels = nullptr;
    uint32_t width = 0;
    uint32_t height = 0;
    uint32_t stridePixels = 0;

    bool isValid() const {
        return pixels != nullptr && width > 0 && height > 0 && stridePixels >= width;
    }
};

/**
 * @brief Abstract progress source for boot loading animation.
 *
 * Returns a value in [0.0, 1.0] when determinate progress is known,
 * or a negative value (< 0.0) when progress is indeterminate.
 */
class IProgressSource {
public:
    virtual ~IProgressSource() = default;
    virtual double pollProgress() = 0;
};

/**
 * @brief Abstract display backend interface (implemented by Linux DRM/KMS or future custom kernel).
 */
class IDisplayBackend {
public:
    virtual ~IDisplayBackend() = default;

    virtual bool initialize(uint32_t preferredWidth, uint32_t preferredHeight) = 0;
    virtual uint32_t width() const = 0;
    virtual uint32_t height() const = 0;

    virtual bool acquireBackBuffer(PixelBufferView& outView) = 0;
    virtual bool present() = 0;
    virtual void shutdown() = 0;
};

} // namespace os::bootgfx
