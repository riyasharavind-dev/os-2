#pragma once

#include "os/bootgfx/BootGraphicsTypes.hpp"

namespace os::bootgfx {

/**
 * @brief Smoothly animates determinate or indeterminate boot loading progress.
 */
class BootAnimationState {
public:
    void reset();

    /**
     * @brief Advances animation by dtSeconds using the latest polled progress.
     * @param polledProgress [0.0, 1.0] for determinate, or < 0.0 for indeterminate.
     * @param dtSeconds Elapsed time since previous frame.
     */
    void update(double polledProgress, double dtSeconds);

    double displayedProgress() const { return displayedProgress_; }
    bool isIndeterminate() const { return indeterminate_; }
    double indeterminatePhase() const { return indeterminatePhase_; }

private:
    double targetProgress_ = 0.0;
    double displayedProgress_ = 0.0;
    double indeterminatePhase_ = 0.0;
    bool indeterminate_ = true;
};

/**
 * @brief Pure software pixel renderer for the minimal OS boot screen.
 *
 * Renders only a pure black (#000000) background and one thin white (#FFFFFF)
 * horizontal loading bar centered horizontally and slightly below vertical center.
 */
class BootRenderer {
public:
    static constexpr uint32_t kBlackPixel = 0xFF000000u;
    static constexpr uint32_t kTrackPixel = 0xFF222222u;
    static constexpr uint32_t kWhitePixel = 0xFFFFFFFFu;

    void render(const PixelBufferView& target, const BootAnimationState& state) const;
};

} // namespace os::bootgfx
