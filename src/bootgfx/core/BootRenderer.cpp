#include "os/bootgfx/BootRenderer.hpp"

#include <algorithm>
#include <cmath>

namespace os::bootgfx {

void BootAnimationState::reset() {
    targetProgress_ = 0.0;
    displayedProgress_ = 0.0;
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
        const double alpha = 1.0 - std::exp(-8.0 * dt);
        displayedProgress_ += (targetProgress_ - displayedProgress_) * alpha;
        if (std::abs(targetProgress_ - displayedProgress_) < 0.001) {
            displayedProgress_ = targetProgress_;
        }
    } else {
        indeterminate_ = true;
        indeterminatePhase_ += dt * 0.65;
        if (indeterminatePhase_ >= 1.0) {
            indeterminatePhase_ -= std::floor(indeterminatePhase_);
        }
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

    // 4. Compute white fill span [fillStart, fillEnd)
    uint32_t fillStart = 0;
    uint32_t fillEnd = 0;

    if (!state.isIndeterminate()) {
        const double p = std::clamp(state.displayedProgress(), 0.0, 1.0);
        fillEnd = static_cast<uint32_t>(std::round(static_cast<double>(barW) * p));
    } else {
        // Smooth indeterminate white segment gliding across the track
        const uint32_t segW = std::max(32u, barW / 3u);
        const double travel = static_cast<double>(barW + segW);
        const double rawStart = state.indeterminatePhase() * travel - static_cast<double>(segW);
        const int64_t s = static_cast<int64_t>(std::floor(rawStart));
        const int64_t e = s + static_cast<int64_t>(segW);
        fillStart = static_cast<uint32_t>(std::clamp<int64_t>(s, 0, barW));
        fillEnd = static_cast<uint32_t>(std::clamp<int64_t>(e, 0, barW));
    }

    if (fillEnd > fillStart) {
        for (uint32_t dy = 0; dy < barH; ++dy) {
            uint32_t* row = target.pixels + static_cast<size_t>(barY + dy) * target.stridePixels;
            std::fill_n(row + barX + fillStart, fillEnd - fillStart, kWhitePixel);
        }
    }
}

} // namespace os::bootgfx
