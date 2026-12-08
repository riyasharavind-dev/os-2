#include "BiometricAuthManager.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QTemporaryDir>

#include <cassert>
#include <cmath>
#include <iostream>
#include <sys/stat.h>

using os::shell::BiometricAuthManager;

namespace {

BiometricAuthManager::FrameData makeSyntheticFaceFrame(int variant, double brightnessShift) {
    BiometricAuthManager::FrameData f;
    f.width = 64;
    f.height = 64;
    f.luma.resize(64 * 64, 100);
    f.valid = true;

    for (int y = 0; y < f.height; ++y) {
        for (int x = 0; x < f.width; ++x) {
            double val = 110.0 + brightnessShift;
            if (variant == 0) {
                // Synthetic face A: symmetric eyes + mouth + nose gradient
                if (y >= 20 && y <= 24 && ((x >= 22 && x <= 26) || (x >= 38 && x <= 42))) {
                    val -= 65.0;
                } else if (x >= 30 && x <= 34 && y >= 26 && y <= 36) {
                    val += 40.0;
                } else if (y >= 40 && y <= 43 && x >= 25 && x <= 39) {
                    val -= 55.0;
                }
            } else {
                // Synthetic unknown face B: inverted/different geometry
                if (x >= 18 && x <= 46 && y >= 18 && y <= 22) {
                    val -= 70.0;
                } else if (y >= 30 && y <= 45 && x >= 28 && x <= 36) {
                    val -= 60.0;
                }
            }
            val = std::max(0.0, std::min(255.0, val));
            f.luma[static_cast<size_t>(y * f.width + x)] = static_cast<uint8_t>(val);
        }
    }
    return f;
}

BiometricAuthManager::FrameData makeDarkShutterFrame() {
    BiometricAuthManager::FrameData f;
    f.width = 64;
    f.height = 64;
    f.luma.resize(64 * 64, 2); // Near-zero uniform dark frame
    f.valid = true;
    return f;
}

void testEnrollmentMatchingAndRemoval() {
    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    BiometricAuthManager bio;
    bio.setStorageRootForTesting(tempDir.path());
    bio.setActiveUser(QStringLiteral("os"));

    std::vector<BiometricAuthManager::FrameData> enrollFrames{
        makeSyntheticFaceFrame(0, 0.0),
        makeSyntheticFaceFrame(0, 2.0),
        makeSyntheticFaceFrame(0, -1.5),
        makeSyntheticFaceFrame(0, 1.5)
    };

    QString err;
    assert(bio.evaluateFramesForEnrollment(enrollFrames, &err));
    assert(bio.enrolled());
    assert(bio.faceUnlockEnabled());
    assert(!bio.cameraActive());

    const QString tmplPath = QDir(tempDir.path()).filePath(QStringLiteral("os.tmpl"));
    assert(QFileInfo::exists(tmplPath));
    struct stat st{};
    assert(::stat(tmplPath.toUtf8().constData(), &st) == 0);
    assert((st.st_mode & 0777) == 0600);

    // Known face should match
    std::vector<BiometricAuthManager::FrameData> authFrames{
        makeSyntheticFaceFrame(0, 0.5),
        makeSyntheticFaceFrame(0, 2.5),
        makeSyntheticFaceFrame(0, -1.0)
    };
    assert(bio.evaluateFramesForAuth(authFrames, &err));
    assert(bio.authState() == BiometricAuthManager::AuthState::AuthSuccess);

    // Unknown face should be rejected
    std::vector<BiometricAuthManager::FrameData> unknownFrames{
        makeSyntheticFaceFrame(1, 0.0),
        makeSyntheticFaceFrame(1, 2.0),
        makeSyntheticFaceFrame(1, -1.5)
    };
    assert(!bio.evaluateFramesForAuth(unknownFrames, &err));
    assert(bio.authState() == BiometricAuthManager::AuthState::AuthFailed);
    assert(bio.failedAttempts() == 1);

    // Remove enrollment
    bio.removeEnrollment();
    assert(!bio.enrolled());
    assert(!bio.faceUnlockEnabled());
    assert(!QFileInfo::exists(tmplPath));
}

void testLivenessAndShutterAndLockout() {
    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    BiometricAuthManager bio;
    bio.setStorageRootForTesting(tempDir.path());
    bio.setActiveUser(QStringLiteral("os"));

    std::vector<BiometricAuthManager::FrameData> enrollFrames{
        makeSyntheticFaceFrame(0, 0.0),
        makeSyntheticFaceFrame(0, 2.0),
        makeSyntheticFaceFrame(0, -1.5)
    };
    assert(bio.evaluateFramesForEnrollment(enrollFrames));

    // Static photo (identical frames) should fail liveness
    const auto staticFrame = makeSyntheticFaceFrame(0, 0.0);
    std::vector<BiometricAuthManager::FrameData> staticFrames{staticFrame, staticFrame, staticFrame};
    QString err;
    assert(!bio.evaluateFramesForAuth(staticFrames, &err));
    assert(bio.authState() == BiometricAuthManager::AuthState::AuthFailed);

    // Shutter closed / dark frame should trigger CameraUnavailable
    std::vector<BiometricAuthManager::FrameData> darkFrames{
        makeDarkShutterFrame(), makeDarkShutterFrame(), makeDarkShutterFrame()
    };
    assert(!bio.evaluateFramesForAuth(darkFrames, &err));
    assert(bio.authState() == BiometricAuthManager::AuthState::CameraUnavailable);

    // Repeated failures trigger lockout
    std::vector<BiometricAuthManager::FrameData> unknownFrames{
        makeSyntheticFaceFrame(1, 0.0),
        makeSyntheticFaceFrame(1, 2.0),
        makeSyntheticFaceFrame(1, -1.5)
    };
    for (int i = 0; i < BiometricAuthManager::kMaxFailedAttempts; ++i) {
        bio.evaluateFramesForAuth(unknownFrames, &err);
    }
    assert(bio.lockoutRemainingSeconds() > 0);
    assert(!bio.evaluateFramesForAuth(enrollFrames, &err));
    assert(bio.authState() == BiometricAuthManager::AuthState::PasswordFallback);

    // Security activity log recorded events without secrets
    assert(!bio.securityActivity().isEmpty());
}

void testCameraUnavailableWithoutHardware() {
    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    BiometricAuthManager bio;
    bio.setStorageRootForTesting(tempDir.path());
    bio.setActiveUser(QStringLiteral("os"));
    bio.setProvidersForTesting(
        []() {
            BiometricAuthManager::CameraCapabilities caps;
            caps.available = false;
            caps.permissionStatus = QStringLiteral("No camera device detected");
            caps.securityLevel = QStringLiteral("Unavailable");
            return caps;
        },
        nullptr);

    assert(!bio.cameraAvailable());
    bio.startEnrollment();
    assert(!bio.enrolling());
    assert(!bio.cameraActive());
    assert(bio.authState() == BiometricAuthManager::AuthState::CameraUnavailable);
}

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    testEnrollmentMatchingAndRemoval();
    testLivenessAndShutterAndLockout();
    testCameraUnavailableWithoutHardware();
    std::cout << "test_biometric_auth: all assertions passed\n";
    return 0;
}
