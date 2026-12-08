#include "BiometricAuthManager.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QTemporaryDir>

#include <cmath>
#include <cstdlib>
#include <iostream>
#include <sys/stat.h>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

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
            double val = 115.0 + brightnessShift;
            if (variant == 0) {
                // Synthetic face A: textured symmetric eyes, nose bridge, and mouth
                if (y >= 20 && y <= 25 && ((x >= 20 && x <= 26) || (x >= 38 && x <= 44))) {
                    val -= ((x + y) % 2 == 0) ? 75.0 : 40.0;
                } else if (x >= 29 && x <= 35 && y >= 26 && y <= 36) {
                    val += (x % 2 == 0) ? 55.0 : 20.0;
                } else if (y >= 40 && y <= 44 && x >= 24 && x <= 40) {
                    val -= ((x % 2 == 0) ? 70.0 : 35.0);
                } else if ((x + y) % 3 == 0) {
                    val += 8.0;
                }
            } else {
                // Synthetic unknown face B: distinct high-contrast geometry
                if (x >= 18 && x <= 46 && y >= 18 && y <= 23) {
                    val -= (x % 2 == 0) ? 80.0 : 30.0;
                } else if (y >= 30 && y <= 46 && x >= 26 && x <= 38) {
                    val -= (y % 2 == 0) ? 70.0 : 25.0;
                } else if ((x * 2 + y) % 3 == 0) {
                    val -= 10.0;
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
    CHECK(tempDir.isValid());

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
    CHECK(bio.evaluateFramesForEnrollment(enrollFrames, &err));
    CHECK(bio.enrolled());
    CHECK(bio.faceUnlockEnabled());
    CHECK(!bio.cameraActive());

    const QString tmplPath = QDir(tempDir.path()).filePath(QStringLiteral("os.tmpl"));
    CHECK(QFileInfo::exists(tmplPath));
    struct stat st{};
    CHECK(::stat(tmplPath.toUtf8().constData(), &st) == 0);
    CHECK((st.st_mode & 0777) == 0600);

    // Known face should match
    std::vector<BiometricAuthManager::FrameData> authFrames{
        makeSyntheticFaceFrame(0, 0.5),
        makeSyntheticFaceFrame(0, 2.5),
        makeSyntheticFaceFrame(0, -1.0)
    };
    CHECK(bio.evaluateFramesForAuth(authFrames, &err));
    CHECK(bio.authState() == BiometricAuthManager::AuthState::AuthSuccess);

    // Unknown face should be rejected
    std::vector<BiometricAuthManager::FrameData> unknownFrames{
        makeSyntheticFaceFrame(1, 0.0),
        makeSyntheticFaceFrame(1, 2.0),
        makeSyntheticFaceFrame(1, -1.5)
    };
    CHECK(!bio.evaluateFramesForAuth(unknownFrames, &err));
    CHECK(bio.authState() == BiometricAuthManager::AuthState::AuthFailed);
    CHECK(bio.failedAttempts() == 1);

    // Remove enrollment
    bio.removeEnrollment();
    CHECK(!bio.enrolled());
    CHECK(!bio.faceUnlockEnabled());
    CHECK(!QFileInfo::exists(tmplPath));
}

void testLivenessAndShutterAndLockout() {
    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    BiometricAuthManager bio;
    bio.setStorageRootForTesting(tempDir.path());
    bio.setActiveUser(QStringLiteral("os"));

    std::vector<BiometricAuthManager::FrameData> enrollFrames{
        makeSyntheticFaceFrame(0, 0.0),
        makeSyntheticFaceFrame(0, 2.0),
        makeSyntheticFaceFrame(0, -1.5)
    };
    CHECK(bio.evaluateFramesForEnrollment(enrollFrames));

    // Static photo (identical frames) should fail liveness
    const auto staticFrame = makeSyntheticFaceFrame(0, 0.0);
    std::vector<BiometricAuthManager::FrameData> staticFrames{staticFrame, staticFrame, staticFrame};
    QString err;
    CHECK(!bio.evaluateFramesForAuth(staticFrames, &err));
    CHECK(bio.authState() == BiometricAuthManager::AuthState::AuthFailed);

    // Shutter closed / dark frame should trigger CameraUnavailable
    std::vector<BiometricAuthManager::FrameData> darkFrames{
        makeDarkShutterFrame(), makeDarkShutterFrame(), makeDarkShutterFrame()
    };
    CHECK(!bio.evaluateFramesForAuth(darkFrames, &err));
    CHECK(bio.authState() == BiometricAuthManager::AuthState::CameraUnavailable);

    // Repeated failures trigger lockout
    std::vector<BiometricAuthManager::FrameData> unknownFrames{
        makeSyntheticFaceFrame(1, 0.0),
        makeSyntheticFaceFrame(1, 2.0),
        makeSyntheticFaceFrame(1, -1.5)
    };
    for (int i = 0; i < BiometricAuthManager::kMaxFailedAttempts; ++i) {
        bio.evaluateFramesForAuth(unknownFrames, &err);
    }
    CHECK(bio.lockoutRemainingSeconds() > 0);
    CHECK(!bio.evaluateFramesForAuth(enrollFrames, &err));
    CHECK(bio.authState() == BiometricAuthManager::AuthState::PasswordFallback);

    // Security activity log recorded events without secrets
    CHECK(!bio.securityActivity().isEmpty());
}

void testCameraUnavailableWithoutHardware() {
    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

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

    CHECK(!bio.cameraAvailable());
    bio.startEnrollment();
    CHECK(!bio.enrolling());
    CHECK(!bio.cameraActive());
    CHECK(bio.authState() == BiometricAuthManager::AuthState::CameraUnavailable);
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
