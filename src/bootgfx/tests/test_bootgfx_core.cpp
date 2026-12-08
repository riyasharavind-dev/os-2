#include "os/bootgfx/BootRenderer.hpp"

#include <cassert>
#include <iostream>
#include <vector>

int main() {
    using namespace os::bootgfx;

    // 1. Test BootAnimationState determinate & indeterminate behavior
    BootAnimationState anim;
    assert(anim.isIndeterminate());
    anim.update(-1.0, 0.1);
    assert(anim.isIndeterminate());
    assert(anim.indeterminatePhase() > 0.0);

    anim.update(0.5, 0.25);
    assert(!anim.isIndeterminate());
    assert(anim.displayedProgress() > 0.0 && anim.displayedProgress() <= 0.5);

    // Monotonic clamping: lower value must not regress target
    const double before = anim.displayedProgress();
    anim.update(0.2, 0.25);
    assert(anim.displayedProgress() >= before);

    // 2. Test BootRenderer pure black background + centered white bar
    constexpr uint32_t kW = 640;
    constexpr uint32_t kH = 480;
    std::vector<uint32_t> pixels(kW * kH, 0x12345678u);
    PixelBufferView view{pixels.data(), kW, kH, kW};

    BootAnimationState fullState;
    for (int i = 0; i < 40; ++i) {
        fullState.update(1.0, 0.1);
    }

    BootRenderer renderer;
    renderer.render(view, fullState);

    // Corners must be pure black (#000000)
    assert(pixels[0] == BootRenderer::kBlackPixel);
    assert(pixels[kW - 1] == BootRenderer::kBlackPixel);
    assert(pixels[(kH - 1) * kW] == BootRenderer::kBlackPixel);
    assert(pixels[kH * kW - 1] == BootRenderer::kBlackPixel);

    // Count white pixels around expected bar row (56% of 480 = 268)
    uint32_t whiteCount = 0;
    for (uint32_t y = 0; y < kH; ++y) {
        for (uint32_t x = 0; x < kW; ++x) {
            if (pixels[y * kW + x] == BootRenderer::kWhitePixel) {
                ++whiteCount;
                assert(y >= 260 && y <= 280);
            }
        }
    }
    assert(whiteCount > 0);

    std::cout << "os-bootgfx-test passed (white bar pixels=" << whiteCount << ")\n";
    return 0;
}
