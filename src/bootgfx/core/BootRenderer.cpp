#include "os/bootgfx/BootRenderer.hpp"

#include <algorithm>
#include <cmath>

namespace os::bootgfx {

void BootAnimationState::reset() {
    targetProgress_ = 0.0;
    displayedProgress_ = 0.02;
    indeterminatePhase_ = 0.0;
    indeterminate_ = true;
}

void BootAnimationState::update(double polledProgress, double dtSeconds) {
    const double dt = std::clamp(dtSeconds, 0.001, 0.25);

    if (polledProgress >= 0.0) {
        indeterminate_ = false;
        const double clamped = std::clamp(polledProgress, 0.0, 1.0);
        if (clamped > targetProgress_) {
            targetProgress_ = clamped;
        }
    } else {
        // Asymptotic completion curve (0.04 -> 0.94) so bar fills smoothly from left to right
        indeterminate_ = false;
        if (targetProgress_ < 0.04) {
            targetProgress_ = 0.04;
        }
        const double remaining = 0.94 - targetProgress_;
        if (remaining > 0.001) {
            targetProgress_ += remaining * (1.0 - std::exp(-0.28 * dt));
        }
    }

    const double alpha = 1.0 - std::exp(-6.0 * dt);
    displayedProgress_ += (targetProgress_ - displayedProgress_) * alpha;
    if (std::abs(targetProgress_ - displayedProgress_) < 0.001) {
        displayedProgress_ = targetProgress_;
    }
}

void BootRenderer::render(const PixelBufferView& target, const BootAnimationState& state) const {
    if (!target.isValid()) {
        return;
    }

    // 1. Fill entire frame with pure black (#000000)
    for (uint32_t y = 0; y < target.height; ++y) {
        uint32_t* row = target.pixels + static_cast<size_t>(y) * target.stridePixels;
        std::fill_n(row, target.width, kBlackPixel);
    }

    // 2. Compute thin horizontal bar geometry (centered horizontally, slightly below center)
    const uint32_t barW = std::clamp(target.width / 6u, 180u, 300u);
    const uint32_t barH = std::clamp(target.height / 192u, 3u, 5u);
    const uint32_t barX = (target.width > barW) ? (target.width - barW) / 2u : 0u;
    const uint32_t barY = std::min(
        target.height - barH,
        static_cast<uint32_t>(static_cast<double>(target.height) * 0.56));

    // 3. Draw subtle dark track
    for (uint32_t dy = 0; dy < barH; ++dy) {
        uint32_t* row = target.pixels + static_cast<size_t>(barY + dy) * target.stridePixels;
        std::fill_n(row + barX, barW, kTrackPixel);
    }

    // 4. Draw completion fill from left to right
    const double p = std::clamp(state.displayedProgress(), 0.0, 1.0);
    const uint32_t fillW = static_cast<uint32_t>(std::round(static_cast<double>(barW) * p));
    if (fillW > 0) {
        for (uint32_t dy = 0; dy < barH; ++dy) {
            uint32_t* row = target.pixels + static_cast<size_t>(barY + dy) * target.stridePixels;
            std::fill_n(row + barX, fillW, kWhitePixel);
        }
    }
}

} // namespace os::bootgfx
