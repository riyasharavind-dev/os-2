#include "os/bootgfx/BootRenderer.hpp"
#include "os/bootgfx/DrmDisplayBackend.hpp"
#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"

#include <chrono>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <thread>
#include <unistd.h>

namespace {

volatile sig_atomic_t g_stopRequested = 0;

void handleSignal(int) {
    g_stopRequested = 1;
}

class FileProgressSource final : public os::bootgfx::IProgressSource {
public:
    explicit FileProgressSource(std::string path)
        : path_(std::move(path)) {}

    double pollProgress() override {
        if (path_.empty()) {
            return -1.0;
        }
        std::ifstream in(path_);
        if (!in.is_open()) {
            return -1.0;
        }
        double val = -1.0;
        if (!(in >> val)) {
            return -1.0;
        }
        return val;
    }

private:
    std::string path_;
};

void writePidFile(const std::string& pidPath) {
    if (pidPath.empty()) {
        return;
    }
    std::ofstream out(pidPath, std::ios::trunc);
    if (out.is_open()) {
        out << getpid() << '\n';
    }
}

void removePidFile(const std::string& pidPath) {
    if (!pidPath.empty()) {
        unlink(pidPath.c_str());
    }
}

} // namespace

int main(int argc, char* argv[]) {
    os::common::Config osConf;
    osConf.loadFromFile(OS_DEFAULT_CONF_PATH);

    uint32_t prefW = static_cast<uint32_t>(std::max(0, osConf.getInt("display_width", 1366)));
    uint32_t prefH = static_cast<uint32_t>(std::max(0, osConf.getInt("display_height", 768)));
    std::string drmDev = osConf.getString("drm_device", "/dev/dri/card0");
    std::string progressFile;
    std::string pidFile = "/run/os-boot-renderer.pid";
    double testSeconds = 0.0;
    bool earlyBoot = false;

    for (int i = 1; i < argc; ++i) {
        if (std::strcmp(argv[i], "--width") == 0 && i + 1 < argc) {
            prefW = static_cast<uint32_t>(std::atoi(argv[++i]));
        } else if (std::strcmp(argv[i], "--height") == 0 && i + 1 < argc) {
            prefH = static_cast<uint32_t>(std::atoi(argv[++i]));
        } else if (std::strcmp(argv[i], "--drm-device") == 0 && i + 1 < argc) {
            drmDev = argv[++i];
        } else if (std::strcmp(argv[i], "--progress-file") == 0 && i + 1 < argc) {
            progressFile = argv[++i];
        } else if (std::strcmp(argv[i], "--pid-file") == 0 && i + 1 < argc) {
            pidFile = argv[++i];
        } else if (std::strcmp(argv[i], "--test-seconds") == 0 && i + 1 < argc) {
            testSeconds = std::atof(argv[++i]);
        } else if (std::strcmp(argv[i], "--early-boot") == 0) {
            earlyBoot = true;
        }
    }

    if (earlyBoot && argc > 0 && argv[0] && argv[0][0] != '\0') {
        // Tell systemd not to kill this initramfs process across switch_root
        argv[0][0] = '@';
        setsid();
    }

    struct sigaction sa{};
    sa.sa_handler = handleSignal;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGTERM, &sa, nullptr);
    sigaction(SIGINT, &sa, nullptr);
    sigaction(SIGUSR1, &sa, nullptr);

    os::bootgfx::DrmDisplayBackend backend(drmDev);

    // Wait briefly if early boot DRM device is still settling
    bool ready = false;
    for (int attempt = 0; attempt < 30 && !g_stopRequested; ++attempt) {
        if (backend.initialize(prefW, prefH)) {
            ready = true;
            break;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }

    if (!ready) {
        os::common::Logger::error("os-boot-renderer", "Unable to initialize DRM display backend");
        return 1;
    }

    writePidFile(pidFile);

    FileProgressSource progressSource(progressFile);
    os::bootgfx::BootAnimationState animState;
    os::bootgfx::BootRenderer renderer;

    const auto startTime = std::chrono::steady_clock::now();
    auto lastFrame = startTime;

    while (!g_stopRequested) {
        const auto now = std::chrono::steady_clock::now();
        const double dt = std::chrono::duration<double>(now - lastFrame).count();
        lastFrame = now;

        if (testSeconds > 0.0 &&
            std::chrono::duration<double>(now - startTime).count() >= testSeconds) {
            break;
        }

        const double polled = progressSource.pollProgress();
        animState.update(polled, dt);

        os::bootgfx::PixelBufferView view;
        if (backend.acquireBackBuffer(view)) {
            renderer.render(view, animState);
            backend.present();
        }

        std::this_thread::sleep_for(std::chrono::milliseconds(33));
    }

    // Brief 100% completion frame before handing DRM/KMS over to os-shell
    animState.update(1.0, 0.25);
    animState.update(1.0, 0.25);
    os::bootgfx::PixelBufferView finalView;
    if (backend.acquireBackBuffer(finalView)) {
        renderer.render(finalView, animState);
        backend.present();
    }

    backend.shutdown();
    removePidFile(pidFile);
    os::common::Logger::info("os-boot-renderer", "Released DRM/KMS cleanly");
    return 0;
}
